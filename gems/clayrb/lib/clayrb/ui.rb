# frozen_string_literal: true

require "clayrb/core"
require_relative "ui/version"
require_relative "ui/color"
require_relative "ui/sizing"
require_relative "ui/declaration"
require_relative "ui/theme"
require_relative "ui/style"
require_relative "ui/component"
require_relative "ui/builder"

module Clayrb
  # High-level entry point: one UI per clay context.
  #
  #     ui = Clayrb::UI.new(width: 80, height: 24, measure_text: renderer)
  #     commands = ui.layout do |c|
  #       c.box(:root, width: :grow, height: :grow, padding: 1) { c.text "hi" }
  #     end
  #     renderer.render(commands)
  #
  # Anything responding to #measure_text(text, config) (e.g. a renderer) can be
  # passed as `measure_text:`, as can a lambda.
  #
  # `builder:` is the Builder subclass layouts are built with, for extensions
  # that add DSL methods (e.g. clayrb-reactive).
  #
  # `theme:` (a Clayrb::Theme, default Theme::DEFAULT) resolves the tokens in
  # styles and options (`bg: :surface`); change it with #theme=.
  class UI
    Raw = Core::Raw

    attr_reader :context, :width, :height, :builder, :theme

    def initialize(width:, height:, measure_text:, builder: Builder, theme: Theme::DEFAULT, **context_options)
      @width = width
      @height = height
      self.theme = theme
      @context = Core::Context.new(width: width, height: height,
                                   measure_text: measurer(measure_text), **context_options)
      @builder = builder.new(self)
      @id_cache = {}
    end

    # Builds one frame. Returns Clayrb::Core::RenderCommands (valid until the
    # next #layout call). Raises Core::LayoutError if clay reported errors.
    def layout(&block)
      raise ArgumentError, "layout needs a block" unless block

      @context.layout { @builder.__frame(block) }
    rescue Core::LayoutError => e
      raise name_floating_parents(e)
    end

    # Switches theme; takes effect at the next #layout. Each Style compiles
    # once for a theme it hasn't seen, so switching back and forth is cheap.
    def theme=(theme)
      raise ArgumentError, "theme: expected a Clayrb::Theme, got #{theme.inspect}" unless theme.is_a?(Theme)

      @theme = theme
    end

    # Call outside #layout, like #pointer, #scroll and #reset_measure_cache.
    def resize(width, height)
      @width = width
      @height = height
      with_context { Raw.set_layout_dimensions([width, height]) }
    end

    # Feed pointer state before #layout. Fires on_hover callbacks from the
    # previous frame.
    def pointer(x, y, down: false)
      with_context { Raw.set_pointer_state([x, y], down) }
    end

    # Feed scroll input before #layout.
    def scroll(dx, dy, dt:, drag: false)
      with_context { Raw.update_scroll_containers(drag, [dx, dy], dt) }
    end

    # Layout results from the last frame, e.g. `ui.bounds(:sidebar) => {x:, y:, width:, height:}`
    # Also usable inside #layout, where it still reports the previous frame
    # (an element first declared this frame reads as zero-sized until then).
    def bounds(id)
      data = with_context { Raw.get_element_data(element_id(id)) }
      data[:found] ? data[:bounding_box] : nil
    end

    def pointer_over?(id) = with_context { Raw.pointer_over(element_id(id)) }

    # Every element under the pointer (as fed by #pointer, against the last
    # frame's layout), as element-id hashes, e.g. `[{id: 123, ...}, ...]`.
    # Includes anonymous elements (clay gives them generated ids).
    # @return [Array<Hash>]
    def pointer_over_ids = with_context { Raw.get_pointer_over_ids }

    # Scroll position of a scroll container from the last frame, e.g.
    # `{x: 0.0, y: -40.0}` (content offsets are negative), or nil if there's no
    # scroll container with that id. Call it outside #layout (raises
    # Core::LayoutStateError inside one, where clay's lookup is unreliable).
    # @param id [Symbol, String, Array] element id, as given to `box`
    # @return [Hash, nil]
    def scroll_position(id)
      data = with_context { Raw.get_scroll_container_data(element_id(id)) }
      data[:found] ? data[:scroll_position] : nil
    end

    # Moves a scroll container (an element declared with `scroll:`). Omitted
    # axes keep their current position. Takes effect on the next #layout;
    # call it outside #layout (raises Core::LayoutStateError inside one).
    # @example Keep row 12 in view (rows 1 unit tall)
    #   ui.scroll_to(:list, y: -12)
    # @param id [Symbol, String, Array] element id, as given to `box`
    # @param x [Numeric, nil] new horizontal position (<= 0)
    # @param y [Numeric, nil] new vertical position (<= 0)
    # @return [Boolean] false if there's no scroll container with that id
    def scroll_to(id, x: nil, y: nil)
      current = scroll_position(id) or return false
      with_context { Raw.set_scroll_position(element_id(id), [x || current[:x], y || current[:y]]) }
    end

    def debug=(on)
      with_context { Raw.set_debug_mode_enabled(on) }
    end

    # Drop clay's cached word measurements, e.g. after fonts were reloaded.
    def reset_measure_cache
      with_context { Raw.reset_measure_text_cache }
    end

    def culling=(on)
      with_context { Raw.set_culling_enabled(on) }
    end

    # Symbol/String -> clay id; [name, Integer] -> indexed id (CLAY_IDI);
    # any other Array (e.g. [:header, :name], [:cell, 3, :size]) -> an id
    # from its parts joined with "/". Returns a
    # precompiled Core::Structs::ElementId (cached, in one cache shared with
    # the Builder; cleared past Builder::ID_CACHE_LIMIT entries so per-frame
    # ids can't grow it without bound), or passes a Hash/struct through.
    def element_id(id)
      return id if id.is_a?(Hash) || id.is_a?(Core::Struct)

      cache = @id_cache
      cache[id] || begin
        cache.clear if cache.size > Builder::ID_CACHE_LIMIT
        hash = with_context do
          case id
          when Symbol, String then Raw.hash_string(id.to_s, 0, 0)
          when Array
            raise ArgumentError, "empty element id" if id.empty?

            if id.length == 2 && id[1].is_a?(Integer)
              Raw.hash_string(id[0].to_s, id[1], 0) # == CLAY_IDI(name, index)
            else
              Raw.hash_string(id.map(&:to_s).join("/"), 0, 0)
            end
          else raise ArgumentError, "element ids are Symbols, Strings or Arrays of parts, got #{id.inspect}"
          end
        end
        cache[id.frozen? ? id : id.dup.freeze] = Core::Structs::ElementId.new(hash)
      end
    end

    private

    # Errors about a missing floating parent carry its numeric :parent_id;
    # add the name it was given (`floating: { parent: :sidebar }`), if known,
    # to them and to the exception's message.
    def name_floating_parents(error)
      message = error.message
      error.errors.each do |err|
        next unless (parent = err[:parent_id])

        name, = @id_cache.find { |_, id| id.to_h[:id] == parent }
        next unless name

        err[:parent_name] = name
        err[:message] = err[:message].sub("element id #{parent}", "element id #{parent} (#{name.inspect})")
        message = message.sub("element id #{parent},", "element id #{parent} (#{name.inspect}),")
      end
      message == error.message ? error : error.exception(message)
    end

    def with_context
      @context.make_current unless @context.current?
      yield
    end

    def measurer(obj)
      return obj if obj.nil? || obj.is_a?(Proc) || obj.is_a?(Method)
      return obj.method(:measure_text) if obj.respond_to?(:measure_text)
      return obj if obj.respond_to?(:call)

      raise ArgumentError, "measure_text: expects a callable or an object with #measure_text(text, config)"
    end
  end
end
