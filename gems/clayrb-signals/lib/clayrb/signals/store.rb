# frozen_string_literal: true

module Clayrb
  module Signals
    # A Hash-like object with one signal per key (Vue's reactive(), Solid's
    # createStore), so readers only depend on the keys they read.
    #
    #     state = Clayrb::Signals.reactive(count: 0, user: { name: "Ada" })
    #     state.count += 1
    #     state.user.name          # nested hashes become stores too
    #     state[:count]            # same as state.count
    #     state.mutate(:items) { _1 << "x" }   # in-place change of a value
    #
    # Arrays and other objects are stored as they are: replace them, or use
    # #mutate, so readers are notified.
    class Store
      def initialize(hash = {})
        @signals = {}
        @keys = Signal.new(0, equals: false) # bumped when keys are added
        hash.each { |k, v| @signals[k.to_sym] = Signal.new(wrap(v)) }
      end

      def [](key)
        key = key.to_sym
        if (sig = @signals[key])
          sig.value
        else
          @keys.value # depend on the key appearing later
          nil
        end
      end

      def []=(key, value)
        key = key.to_sym
        if (sig = @signals[key])
          sig.value = wrap(value)
        else
          @signals[key] = Signal.new(wrap(value))
          @keys.notify
        end
      end

      def key?(key)
        @keys.value
        @signals.key?(key.to_sym)
      end

      def keys
        @keys.value
        @signals.keys
      end

      # Yields [key, value] for every key (tracked).
      def each(&block)
        return enum_for(:each) unless block

        keys.each { |k| block.call(k, self[k]) }
        self
      end

      # Changes a value in place and notifies its readers.
      def mutate(key, &block)
        sig = @signals.fetch(key.to_sym) { raise KeyError, "no key #{key.inspect}" }
        sig.mutate(&block)
      end

      # The signal behind a key, e.g. to pass to `watch`.
      def signal(key) = @signals.fetch(key.to_sym) { raise KeyError, "no key #{key.inspect}" }

      # Plain nested Hash (reads every key, so it's tracked on all of them).
      def to_h
        keys.to_h do |k|
          v = self[k]
          [k, v.is_a?(Store) ? v.to_h : v]
        end
      end

      def inspect = "#<#{self.class.name} #{Runtime.untracked { to_h }.inspect}>"

      def respond_to_missing?(name, include_private = false)
        name.end_with?("=") || @signals.key?(name) || super
      end

      def method_missing(name, *args)
        if name.end_with?("=") && args.size == 1
          self[name.to_s.chomp("=")] = args[0]
        elsif args.empty? && @signals.key?(name)
          @signals[name].value
        else
          super
        end
      end

      private

      def wrap(value) = value.is_a?(Hash) ? Store.new(value) : value
    end
  end
end
