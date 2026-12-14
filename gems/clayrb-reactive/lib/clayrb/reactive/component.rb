# frozen_string_literal: true

module Clayrb
  module Reactive
    # A component with state that lives across frames. `setup` runs once, when
    # it first renders (Vue's setup, a Solid component body); `render` runs
    # every frame the app draws.
    #
    #     class Counter < Clayrb::Reactive::Component
    #       prop :label, default: "Count"
    #
    #       def setup
    #         @count = signal(0)
    #         @double = computed { @count.value * 2 }
    #         on_mount { puts "first frame laid out" }
    #       end
    #
    #       def render(c)
    #         c.box(id(:button), padding: 1, on_click: -> { @count.value += 1 }) do
    #           c.text "#{label}: #{@count.value} (x2 = #{@double.value})"
    #         end
    #       end
    #     end
    #
    #     c.render Counter, label: "Clicks"
    #     c.render Counter, key: item.id   # key: identity among siblings
    #
    # Identity: an instance is kept for as long as each frame renders a
    # component of the same class at the same place, i.e. under the same
    # parent component with the same key (or, without key:, the same position
    # among unkeyed siblings of its class). A frame that doesn't render it
    # unmounts it: its scope is disposed, so effects, watchers, timers and
    # on_unmount callbacks created in setup are stopped/run.
    #
    # Props are reactive: readers (methods named after the props) are tracked,
    # so computeds and watchers in setup follow them. Don't override
    # #initialize; use #setup.
    class Component < Clayrb::Component
      include Signals::Methods

      # Prop definition.
      Prop = Struct.new(:name, :default, :default_block) do
        def default_for(component)
          default_block ? component.instance_exec(&default_block) : default
        end
      end

      class << self
        # Declares props with readers. A default block runs per instance.
        def prop(*names, default: nil, &default_block)
          names.each do |name|
            own_props[name] = Prop.new(name, default, default_block)
            define_method(name) { @__props[name].value }
          end
        end

        # All props, inherited ones included.
        def props
          inherited = superclass.respond_to?(:props) ? superclass.props : {}
          inherited.merge(own_props)
        end

        private

        def own_props = @own_props ||= {}
      end

      # The App, the instance's path (its identity) and the parent component.
      attr_reader :app, :path, :parent

      # Runs once, before the first render. Create signals, computeds,
      # effects and watchers here: they're owned by the component.
      def setup; end

      # Declares this component's elements. Called every frame.
      def render(_builder)
        raise NotImplementedError, "#{self.class} must implement #render(builder)"
      end

      # --- lifecycle ------------------------------------------------------

      # Runs after the first frame this component appeared in was laid out
      # (so `app.bounds` has its elements). Children mount before parents.
      def on_mount(&block) = (@__on_mount ||= []) << block

      # Runs when the component is unmounted.
      def on_unmount(&block) = @__scope.on_cleanup(&block)

      def mounted? = @__mounted

      # --- ids, focus, timers ---------------------------------------------

      # An element id unique to this instance, e.g. `c.box(id(:button))`.
      # Use it so several instances don't collide.
      def id(*parts)
        @__ids[parts] ||= [*@path, *parts].freeze
      end

      def focus(element = nil) = @app.focus(element)
      def focused?(element) = @app.focused?(element)

      # Like App#after/#every, but cancelled when the component unmounts.
      def after(seconds, &block) = timer(seconds, nil, block)
      def every(seconds, &block) = timer(seconds, seconds, block)

      # --- dependency injection (Vue provide/inject, Solid context) -------

      # Makes `value` available to descendants via #inject.
      def provide(key, value)
        (@__provides ||= {})[key] = value
      end

      # The nearest ancestor's provided value (or the app's, see
      # App#provide). Raises KeyError unless a default is given.
      def inject(key, *default)
        comp = @parent
        while comp
          provides = comp.__provides
          return provides[key] if provides&.key?(key)

          comp = comp.parent
        end
        return @app.provides[key] if @app.provides.key?(key)
        return default.first unless default.empty?

        raise KeyError, "nothing provides #{key.inspect} to #{self.class}"
      end

      def invalidate! = @app.invalidate!

      def inspect = "#<#{self.class.name} #{@path.inspect}>"

      # --- internals, called by Components --------------------------------

      # @api private
      def __provides = @__provides

      # @api private
      def __mount(app, path, parent, props)
        @app = app
        @path = path
        @parent = parent
        @__ids = {}
        @__mounted = false
        @__timers = nil
        @__scope = Signals::Scope.new(parent: app.root_scope)
        defs = self.class.props
        check_props(defs, props)
        @__props = defs.to_h do |name, prop|
          [name, Signals::Signal.new(props.key?(name) ? props[name] : prop.default_for(self))]
        end
        @__scope.run { setup }
      end

      # @api private
      def __update(props)
        defs = self.class.props
        check_props(defs, props)
        @__props.each do |name, signal|
          if props.key?(name)
            signal.value = props[name]
          elsif !(prop = defs[name]).default_block
            signal.value = prop.default # props left out go back to their default
          end
        end
      end

      # @api private
      def __mounted
        @__mounted = true
        callbacks = @__on_mount or return
        @__on_mount = nil
        @__scope.run { callbacks.each(&:call) }
      end

      # @api private
      def __unmount
        @__mounted = false
        @__scope.dispose
      end

      private

      def check_props(defs, props)
        props.each_key do |name|
          next if defs.key?(name)

          raise ArgumentError, "#{self.class} has no prop #{name.inspect} (declare it with `prop #{name.inspect}`)"
        end
      end

      # Live timers are tracked so unmounting cancels them; finished ones
      # remove themselves.
      def timer(seconds, interval, block)
        raise ArgumentError, "timer needs a block" unless block

        unless @__timers
          timers = @__timers = {}.compare_by_identity
          @__scope.on_cleanup { timers.keys.each(&:cancel) }
        end
        timers = @__timers
        t = @app.schedule(seconds, interval: interval, on_done: ->(done) { timers.delete(done) }, &block)
        timers[t] = true
        t
      end
    end
  end
end
