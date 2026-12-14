# frozen_string_literal: true

module Clayrb
  module Reactive
    # A pending App#after / App#every callback.
    class Timer
      attr_reader :due, :interval

      # @api private
      attr_writer :due

      def initialize(due, interval, block, on_done)
        @due = due
        @interval = interval
        @block = block
        @on_done = on_done
        @cancelled = false
      end

      def cancel
        return if @cancelled

        @cancelled = true
        @on_done&.call(self)
      end

      def cancelled? = @cancelled
      def repeating? = !@interval.nil?

      # @api private
      def fire
        @block.call
      ensure
        cancel unless repeating?
      end
    end

    # Timers ordered by due time. Times come from the App's clock.
    class Timers
      def initialize
        @list = []
      end

      def add(timer)
        index = @list.bsearch_index { |t| t.due > timer.due } || @list.size
        @list.insert(index, timer)
        timer
      end

      def next_due
        @list.shift while @list.first&.cancelled?
        @list.first&.due
      end

      def empty? = next_due.nil?

      # Fires every timer due at `now`. A repeating timer that fell behind
      # fires once, then is rescheduled an interval from now.
      def run_due(now)
        while (timer = @list.first) && timer.due <= now
          @list.shift
          next if timer.cancelled?

          if timer.repeating?
            due = timer.due + timer.interval
            timer.due = due > now ? due : now + timer.interval
            add(timer)
          end
          timer.fire
        end
      end
    end
  end
end
