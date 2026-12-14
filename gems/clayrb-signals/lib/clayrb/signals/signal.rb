# frozen_string_literal: true

module Clayrb
  module Signals
    # Node states, shared by Computed and Effect.
    CLEAN = 0 # up to date
    CHECK = 1 # a computed source may have changed: check before using
    DIRTY = 2 # a source changed: must re-run

    # Default change test: `==`, except that identical objects are never a
    # change (so NaN can be stored).
    DEFAULT_EQUALS = ->(a, b) { a.equal?(b) || a == b }

    # Equality option shared by Signal and Computed:
    #
    #     nil   - DEFAULT_EQUALS
    #     false - every write is a change
    #     proc  - ->(old, new) { same? }
    def self.equality(option)
      case option
      when nil, true then DEFAULT_EQUALS
      when false then nil
      else option
      end
    end

    # A value that tracks its readers (Vue's ref, Solid's createSignal).
    #
    #     count = Clayrb::Signals::Signal.new(0)
    #     count.value        # read, tracked
    #     count.value = 1    # write, notifies readers if it changed
    #     count.()           # read; signals are callable, like Solid's getters
    #     count.peek         # read without tracking
    #     count.update { _1 + 1 }
    #     list.mutate { _1 << item }   # in-place change: always notifies
    class Signal
      # @param equals [nil, false, #call] see Signals.equality
      def initialize(value = nil, equals: nil)
        @value = value
        @equals = Signals.equality(equals)
        @observers = nil
      end

      def value
        Runtime.observer&.add_source(self)
        @value
      end
      alias call value
      alias get value

      def value=(new_value)
        return if @equals&.call(@value, new_value)

        @value = new_value
        notify
      end

      # Like #value=, but returns the value (for chaining).
      def set(new_value)
        self.value = new_value
        new_value
      end

      def peek = @value

      # Sets the value to the block's result, given the current one (untracked).
      def update
        self.value = yield(@value)
        @value
      end

      # Changes the value in place and notifies readers (Vue's triggerRef).
      # Plain writes compare with ==, which can't see in-place changes.
      def mutate
        yield @value
        notify
        @value
      end

      def to_proc = method(:value).to_proc

      def inspect = "#<#{self.class.name} #{@value.inspect}>"

      # Tells everything that read this signal that it changed.
      def notify
        observers = @observers or return
        Runtime.batch do
          observers.keys.each { |o| o.mark(DIRTY, self) }
        end
      end

      # @api private
      def add_observer(node) = (@observers ||= {}.compare_by_identity)[node] = true

      # @api private
      def remove_observer(node) = @observers&.delete(node)

      # @api private (a signal is always up to date)
      def refresh; end

      # @api private
      def observed? = !@observers.nil? && !@observers.empty?
    end
  end
end
