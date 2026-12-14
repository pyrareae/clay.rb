# frozen_string_literal: true

module Clayrb
  module Signals
    # Shared machinery of Computed and Effect: runs a block while recording
    # what it reads, subscribes to exactly those sources, and owns whatever
    # the block creates (disposed before each re-run).
    #
    # Change propagation is push-pull, with three states (see CLEAN/CHECK/
    # DIRTY): a signal write marks direct readers DIRTY and everything further
    # downstream CHECK. A CHECK node asks its computed sources to refresh
    # before deciding whether it really needs to re-run, so a computed that
    # recomputes to an equal value stops the change there.
    class Reaction < Owner
      def initialize(parent:)
        super
        @state = DIRTY
        @sources = nil
        @new_sources = nil # non-nil while running: what this run has read so far
      end

      def running? = !@new_sources.nil?

      def dispose
        return if @disposed

        @sources&.each_key { |s| s.remove_observer(self) }
        @sources = nil
        super
      end

      # @api private: a read of `source` during this run. Subscribes right
      # away, so a write later in the same run marks this run stale.
      def add_source(source)
        reads = @new_sources
        return if reads.nil? || reads.key?(source)

        reads[source] = true
        source.add_observer(self) unless @sources&.key?(source)
      end

      # @api private: a source (`from`) changed (DIRTY) or may have (CHECK).
      def mark(state, from)
        return if @disposed
        # Running, and this run hasn't read `from` yet: it'll read the new
        # value, so this run isn't stale. (E.g. a frame that sets a child's
        # props just before the child reads them.)
        return if @new_sources && !@new_sources.key?(from)
        return if @state >= state

        previous = @state
        @state = state
        stale(previous)
      end

      private

      # Subclass hook: state went up from `previous`.
      def stale(previous); end

      # Resolves CHECK by refreshing computed sources (which mark this node
      # DIRTY if their value changed). Returns true if a re-run is needed.
      def needs_run?
        if @state == CHECK
          @sources&.each_key do |source|
            source.refresh
            break if @state == DIRTY
          end
          @state = CLEAN if @state == CHECK
        end
        @state == DIRTY
      end

      def tracked_run
        clean_up
        @state = CLEAN # anything marked while running makes the result stale
        reads = @new_sources = {}.compare_by_identity
        begin
          Runtime.with(self, self) { yield }
        ensure
          @new_sources = nil
          old = @sources
          old&.each_key { |s| s.remove_observer(self) unless reads.key?(s) }
          @sources = reads
        end
      end
    end

    # A cached value derived from other signals (Vue's computed, Solid's
    # createMemo). Lazy: computed on first read, recomputed on the next read
    # after a source changed. Readers are only notified if the result changed.
    #
    #     full = Clayrb::Signals::Computed.new { "#{first.value} #{last.value}" }
    #     full.value
    #
    # The block receives the previous value (nil the first time). Errors are
    # cached and re-raised on every read until a source changes.
    class Computed < Reaction
      # @param equals [nil, false, #call] see Signals.equality
      # @param parent [Owner, nil] owner that disposes it (default: current owner)
      def initialize(equals: nil, parent: Runtime.owner, &fn)
        raise ArgumentError, "computed needs a block" unless fn

        super(parent: parent)
        @fn = fn
        @equals = Signals.equality(equals)
        @value = nil
        @error = nil
        @computed = false
        @observers = nil
      end

      def value
        raise CycleError, "computed reads itself" if running?

        refresh # first, so a recompute now doesn't count as a change mid-read
        Runtime.observer&.add_source(self)
        raise @error if @error

        @value
      end
      alias call value
      alias get value

      # Current value without tracking (still recomputes if stale).
      def peek = Runtime.untracked { value }

      def to_proc = method(:value).to_proc

      def inspect = "#<#{self.class.name} #{@computed ? @value.inspect : '(not computed)'}>"

      # @api private
      def refresh
        return if @disposed && @computed # disposed: keeps its last value

        recompute if needs_run?
      end

      # @api private
      def add_observer(node) = (@observers ||= {}.compare_by_identity)[node] = true

      # @api private
      def remove_observer(node) = @observers&.delete(node)

      private

      def recompute
        old = @value
        error = nil
        begin
          new_value = tracked_run { @fn.call(old) }
        rescue StandardError => e
          error = e
        end
        changed = !@computed || error || @error || !@equals&.call(old, new_value)
        @computed = true
        @error = error
        @value = new_value unless error
        return unless changed && @observers

        @observers.keys.each { |o| o.mark(DIRTY, self) }
      end

      def stale(previous)
        return unless previous == CLEAN && @observers

        @observers.keys.each { |o| o.mark(CHECK, self) }
      end
    end

    # Runs a block now and again whenever what it read changes (Vue's
    # watchEffect, Solid's createEffect). Re-runs happen when the change
    # settles: at the end of the outermost batch, or right after a write
    # outside any batch.
    #
    #     e = Clayrb::Signals::Effect.new { puts count.value }
    #     e.dispose   # stop
    #
    # The block receives what it returned last time (nil the first time).
    # With `scheduler:`, a change calls `scheduler.call(effect)` instead of
    # re-running; call #run yourself when it suits (e.g. on the next frame).
    class Effect < Reaction
      # @param scheduler [#call, nil] called instead of re-running
      # @param defer [Boolean] don't run now (call #run later)
      # @param parent [Owner, nil] owner that disposes it (default: current owner)
      def initialize(scheduler: nil, defer: false, parent: Runtime.owner, &fn)
        raise ArgumentError, "effect needs a block" unless fn

        super(parent: parent)
        @fn = fn
        @scheduler = scheduler
        @queued = false
        @last = nil
        run unless defer
      end

      # Is a change pending (only stays true with a scheduler)?
      def dirty? = @state != CLEAN

      # Runs the block now, tracking reads. Returns its value.
      def run
        raise Error, "effect was disposed" if @disposed

        result = @last = tracked_run { @fn.call(@last) }
        requeue if @state != CLEAN # something it read changed while it ran
        result
      end

      # @api private: called by Runtime.flush
      def flush_run
        @queued = false
        return if @disposed || running? # a running effect requeues itself when done
        return unless needs_run?

        @scheduler ? @scheduler.call(self) : run
      end

      # @api private: dropped from the queue without running
      def dequeued
        @queued = false
      end

      private

      def stale(previous)
        requeue if previous == CLEAN
      end

      def requeue
        return if @queued

        @queued = true
        Runtime.enqueue(self)
        Runtime.flush unless Runtime.batching?
      end
    end
  end
end
