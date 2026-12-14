# frozen_string_literal: true

module Clayrb
  module Reactive
    # Keeps Component instances alive across frames, keyed by their place in
    # the component tree, and mounts/unmounts them. Owned by an App.
    class Components
      # The component being rendered, with its children's position counters.
      Frame = Struct.new(:component, :path, :counts)

      def initialize(app)
        @app = app
        @instances = {} # path => component
        @seen = nil
        @stack = []
        @mounting = []
      end

      def size = @instances.size

      # Instance at `path` (an Array, see Component#path), or nil.
      def [](path) = @instances[path]

      def each(&) = @instances.each_value(&)

      # The component whose render is running, or nil.
      def current = @stack.last&.component

      # @api private (frame lifecycle, used by App)
      def begin_frame
        @seen = {}
        @stack.clear
        @stack << Frame.new(nil, [].freeze, Hash.new(0))
      end

      # Unmounts what this frame didn't render (children first), then runs
      # on_mount for what it rendered for the first time (children first).
      def end_frame
        gone = @instances.reject { |path, _| @seen.key?(path) }
        gone.each_key { |path| @instances.delete(path) }
        @seen = nil
        @stack.clear
        mounting = @mounting
        @mounting = []
        errors = []
        gone.values.reverse_each do |comp|
          comp.__unmount
        rescue StandardError => e
          errors << e
        end
        mounting.reverse_each do |comp|
          comp.__mounted if @instances[comp.path].equal?(comp)
        rescue StandardError => e
          errors << e
        end
        raise errors.first unless errors.empty?
      end

      # A frame that raised: keep everything as it was.
      def abort_frame
        @seen = nil
        @stack.clear
      end

      def dispose_all
        @instances.values.reverse_each(&:__unmount)
        @instances.clear
        @mounting.clear
      end

      # @api private (used by Builder#render)
      def render(builder, klass, key, props, children)
        raise Error, "components can only be rendered inside App#frame" unless @seen

        parent = @stack.last
        slot = key.nil? ? (parent.counts[klass] += 1) - 1 : [:key, key]
        path = [*parent.path, klass.name || "Component#{klass.object_id}", slot].freeze
        if @seen.key?(path)
          raise Error, "two #{klass} components with key #{key.inspect} under the same parent" unless key.nil?
        end
        @seen[path] = true

        comp = @instances[path]
        if comp
          comp.__update(props)
        else
          comp = klass.new
          begin
            comp.__mount(@app, path, parent.component, props)
          rescue StandardError
            comp.__unmount if comp.app # setup raised: drop what it created
            raise
          end
          @instances[path] = comp
          @mounting << comp
        end

        @stack << Frame.new(comp, path, Hash.new(0))
        begin
          comp.render(builder, &children)
        ensure
          @stack.pop
        end
        nil
      end
    end

    class Error < StandardError; end
  end
end
