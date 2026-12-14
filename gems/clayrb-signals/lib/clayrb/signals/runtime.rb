# frozen_string_literal: true

module Clayrb
  module Signals
    # Raised when effects keep re-triggering each other (or themselves)
    # without settling, e.g. an effect that writes a signal it reads.
    class CycleError < StandardError; end

    # Global reactive state: who is tracking reads, who owns new nodes, and
    # the queue of effects waiting to run.
    #
    # Not thread-safe. Read and write signals on one thread (the UI thread);
    # hand results from other threads over with a Queue.
    module Runtime
      # Effects run by a single flush before it gives up with CycleError.
      MAX_FLUSH_RUNS = 100_000

      @observer = nil
      @owner = nil
      @batch_depth = 0
      @queue = []
      @flushing = false

      class << self
        # The Computed/Effect currently recording what it reads, or nil.
        attr_accessor :observer
        # The Owner that new computeds, effects and cleanups attach to, or nil.
        attr_accessor :owner

        # Records a read of `source` by the current observer.
        def track(source)
          @observer&.add_source(source)
        end

        def with(observer, owner)
          prev_observer = @observer
          prev_owner = @owner
          @observer = observer
          @owner = owner
          yield
        ensure
          @observer = prev_observer
          @owner = prev_owner
        end

        def untracked
          prev = @observer
          @observer = nil
          yield
        ensure
          @observer = prev
        end

        def batch
          @batch_depth += 1
          yield
        ensure
          @batch_depth -= 1
          flush if @batch_depth.zero?
        end

        def batching? = @batch_depth.positive?

        def enqueue(effect)
          @queue << effect
        end

        # Runs queued effects until the queue is empty. Effects written to
        # while flushing are queued and picked up by the same loop.
        def flush
          return if @flushing

          @flushing = true
          runs = 0
          first_error = nil
          begin
            until @queue.empty?
              runs += 1
              if runs > MAX_FLUSH_RUNS
                @queue.each(&:dequeued)
                @queue.clear
                raise CycleError, "effects did not settle after #{MAX_FLUSH_RUNS} runs " \
                                  "(an effect probably writes a signal it depends on)"
              end
              effect = @queue.shift
              begin
                effect.flush_run
              rescue StandardError => e
                first_error ||= e
              end
            end
          ensure
            @flushing = false
          end
          raise first_error if first_error
        end

        # For tests: forget everything (after a test left state behind).
        def reset!
          @observer = nil
          @owner = nil
          @batch_depth = 0
          @queue.clear
          @flushing = false
        end
      end
    end
  end
end
