# frozen_string_literal: true

require_relative "signals/version"
require_relative "signals/runtime"
require_relative "signals/owner"
require_relative "signals/signal"
require_relative "signals/reaction"
require_relative "signals/store"
require_relative "signals/attrs"

module Clayrb
  # Fine-grained reactivity in the style of Vue and Solid. No clay dependency.
  #
  #     S = Clayrb::Signals
  #     count  = S.signal(0)
  #     double = S.computed { count.value * 2 }
  #     S.effect { puts "double is #{double.value}" }   # prints 0
  #     count.value = 2                                   # prints 4
  #
  # Or `include Clayrb::Signals::Methods` to call `signal`, `computed`, ...
  # without the prefix.
  module Signals
    # The functional API. Clayrb::Signals responds to all of these too.
    module Methods
      # A writable reactive value. See Signal.
      def signal(value = nil, equals: nil) = Signal.new(value, equals: equals)

      # A cached derived value. See Computed.
      def computed(equals: nil, &fn) = Computed.new(equals: equals, &fn)

      # Runs the block now and whenever what it read changes. Returns the
      # Effect; #dispose stops it. Use `on_cleanup` inside to undo side
      # effects before the next run. See Effect.
      def effect(scheduler: nil, &fn) = Effect.new(scheduler: scheduler, &fn)

      # Calls the block with (new, old) when `source` changes (Vue's watch).
      # `source` is a Signal/Computed, an Array of them, or a block-like
      # getter (a Proc). Only the source is tracked, not the callback.
      # Cleanups registered in the callback run before the next call.
      #
      #     watch(path) { |new_path, old_path| load(new_path) }
      #     watch(-> { [a.value, b.value] }, immediate: true) { |(a, b)| ... }
      #
      # Returns a Scope; #dispose stops watching.
      def watch(source, immediate: false, equals: nil, &callback)
        raise ArgumentError, "watch needs a block" unless callback

        getter = Signals.getter_for(source)
        same = Signals.equality(equals)
        unset = Object.new
        old = unset
        calls = nil
        outer = Scope.new
        outer.run do
          Effect.new do
            new_value = getter.call
            first = old.equal?(unset)
            unless !first && same&.call(old, new_value)
              previous = first ? nil : old
              old = new_value
              if !first || immediate
                Runtime.untracked do
                  calls&.dispose
                  calls = Scope.new(parent: outer)
                  calls.run { callback.call(new_value, previous) }
                end
              end
            end
            nil
          end
        end
        outer
      end

      # Defers effects until the block finishes, so several writes cause one
      # re-run. Returns the block's value.
      def batch(&block) = Runtime.batch(&block)

      # Runs the block without tracking reads. Returns its value.
      def untrack(&block) = Runtime.untracked(&block)

      # Registers cleanup on the current owner (the running effect, computed
      # or scope). Returns nil (and does nothing) outside of one.
      def on_cleanup(&block) = Runtime.owner&.on_cleanup(&block)

      # A Scope owned by the current owner (or by nobody, with detached: true).
      # With a block, runs it in the scope. Returns the scope.
      #
      #     s = scope { effect { ... }; effect { ... } }
      #     s.dispose
      def scope(detached: false, &block)
        s = Scope.new(parent: detached ? nil : Runtime.owner)
        s.run(&block) if block
        s
      end

      # Runs the block in a new detached scope, yielding the scope (so it can
      # dispose itself), and returns the block's value (Solid's createRoot).
      def root(&block)
        s = Scope.new(parent: nil)
        s.run { block.call(s) }
      end

      # Reactive Hash-like object. See Store.
      def reactive(hash = {}) = Store.new(hash)
    end

    include Methods
    extend Methods

    # @api private
    def self.getter_for(source)
      case source
      when Signal, Computed then -> { source.value }
      when Array then -> { source.map { |s| s.respond_to?(:value) ? s.value : s.call } }
      when Proc, Method then source
      else raise ArgumentError, "watch source must be a signal, computed, Array of them, or a Proc"
      end
    end
  end
end
