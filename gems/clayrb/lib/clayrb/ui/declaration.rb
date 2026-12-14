# frozen_string_literal: true

module Clayrb
  # Translates the friendly DSL keywords into Clayrb::Core declaration hashes.
  # Pure functions with no clay calls, so they're cheap to unit test and to cache
  # (see Clayrb::Style).
  module Declaration
    require "set"

    # Sets: O(1) membership for the per-call option checks.
    ELEMENT_KEYS = Set.new(%i[
      width height padding gap direction align align_x align_y
      bg background radius border floating clip scroll image aspect_ratio custom user_data
    ]).freeze
    TEXT_KEYS = Set.new(%i[color size font spacing line_height wrap align user_data]).freeze
    BORDER_KEYS = Set.new(%i[color width between]).freeze
    FLOATING_KEYS = Set.new(%i[to parent offset expand z attach pointer clip]).freeze

    DIRECTIONS = {
      row: :left_to_right, left_to_right: :left_to_right, horizontal: :left_to_right,
      column: :top_to_bottom, top_to_bottom: :top_to_bottom, vertical: :top_to_bottom
    }.freeze
    ALIGN_X = %i[left right center].freeze
    ALIGN_Y = %i[top bottom center].freeze

    module_function

    # @param resolve_id [#call, nil] turns a named id (Symbol/String/Array) into
    #   its Integer clay id, for `floating: { parent: }`. The Builder supplies
    #   one; without it (e.g. Style.new) only Integer/Hash/ElementId parents work.
    # @return [Hash] a Clay_ElementDeclaration hash (without :id)
    def element(opts, resolve_id = nil) = build_element(opts, resolve_id, false)

    # Like #element, for options layered on top of a base (Builder overrides
    # and hover:): omitted fields stay unset so the base's values show through,
    # e.g. a border without width:/color: keeps the base border's. The Builder
    # applies #border_defaults when there is no base border to keep.
    def override(opts, resolve_id = nil) = build_element(opts, resolve_id, true)

    def build_element(opts, resolve_id, override)
      check_keys!(opts, ELEMENT_KEYS, "element")
      decl = {}
      layout = {}

      sizing = {}
      sizing[:width] = Sizing.coerce(opts[:width]) if opts.key?(:width)
      sizing[:height] = Sizing.coerce(opts[:height]) if opts.key?(:height)
      layout[:sizing] = sizing unless sizing.empty?
      layout[:padding] = padding(opts[:padding]) if opts.key?(:padding)
      layout[:child_gap] = opts[:gap] if opts.key?(:gap)
      layout[:layout_direction] = direction(opts[:direction]) if opts.key?(:direction)
      alignment = child_alignment(opts)
      layout[:child_alignment] = alignment if alignment
      decl[:layout] = layout unless layout.empty?

      bg = opts.key?(:bg) ? opts[:bg] : opts[:background]
      decl[:background_color] = Color.coerce(bg) if bg
      decl[:corner_radius] = opts[:radius] if opts.key?(:radius)
      decl[:border] = border(opts[:border], defaults: !override) if opts[:border]
      decl[:floating] = floating(opts[:floating], resolve_id) if opts[:floating]
      decl[:clip] = clip(opts[:clip]) if opts[:clip]
      decl[:image] = { image_data: opts[:image] } unless opts[:image].nil?
      decl[:aspect_ratio] = { aspect_ratio: opts[:aspect_ratio] } if opts[:aspect_ratio]
      decl[:custom] = { custom_data: opts[:custom] } unless opts[:custom].nil?
      decl[:user_data] = opts[:user_data] unless opts[:user_data].nil?
      decl
    end

    # @return [Hash] a Clay_TextElementConfig hash
    def text(opts)
      check_keys!(opts, TEXT_KEYS, "text")
      cfg = {}
      cfg[:text_color] = Color.coerce(opts[:color]) if opts[:color]
      cfg[:font_size] = opts[:size] if opts[:size]
      cfg[:font_id] = opts[:font] if opts[:font]
      cfg[:letter_spacing] = opts[:spacing] if opts[:spacing]
      cfg[:line_height] = opts[:line_height] if opts[:line_height]
      cfg[:wrap_mode] = opts[:wrap] if opts[:wrap]
      cfg[:text_alignment] = opts[:align] if opts[:align]
      cfg[:user_data] = opts[:user_data] unless opts[:user_data].nil?
      cfg
    end

    # CSS-style shorthand -> Clay_Padding hash.
    #
    #     4, [v, h], [t, h, b], [t, r, b, l], { x:, y:, left:, right:, top:, bottom: }
    def padding(value)
      case value
      when Integer then value
      when Array
        t, r, b, l = case value.length
                     when 1 then [value[0]] * 4
                     when 2 then [value[0], value[1], value[0], value[1]]
                     when 3 then [value[0], value[1], value[2], value[1]]
                     when 4 then value
                     else raise ArgumentError, "padding takes 1-4 values, got #{value.inspect}"
                     end
        { left: l, right: r, top: t, bottom: b }
      when Hash
        x = value[:x]
        y = value[:y]
        {
          left: value.fetch(:left, x || 0), right: value.fetch(:right, x || 0),
          top: value.fetch(:top, y || 0), bottom: value.fetch(:bottom, y || 0)
        }
      else raise ArgumentError, "bad padding #{value.inspect}"
      end
    end

    def direction(value)
      DIRECTIONS.fetch(value) { raise ArgumentError, "direction must be one of #{DIRECTIONS.keys.join(', ')}" }
    end

    # align: :center | [x, y] ; align_x: / align_y: override.
    def child_alignment(opts)
      return nil unless opts.key?(:align) || opts.key?(:align_x) || opts.key?(:align_y)

      x, y = case opts[:align]
             when nil then [nil, nil]
             when :center then %i[center center]
             when Array then opts[:align]
             else raise ArgumentError, "align must be :center or [x, y], got #{opts[:align].inspect}"
             end
      x = opts[:align_x] if opts.key?(:align_x)
      y = opts[:align_y] if opts.key?(:align_y)
      raise ArgumentError, "align x must be one of #{ALIGN_X.join(', ')}" if x && !ALIGN_X.include?(x)
      raise ArgumentError, "align y must be one of #{ALIGN_Y.join(', ')}" if y && !ALIGN_Y.include?(y)

      { x: x, y: y }.compact
    end

    # `border: { color:, width: 2 | {left:, ...}, between: 1 }`
    # An Integer width means "outside edges only", like CLAY_BORDER_OUTSIDE.
    # With `defaults:` (a standalone border) an omitted color is white and an
    # omitted width is 1; without (an override) they're left out, so the base
    # element's border color/width are kept.
    def border(value, defaults: true)
      check_keys!(value, BORDER_KEYS, "border")
      width = case value[:width]
              when nil then {}
              when Integer then BORDER_SIDES.to_h { |side| [side, value[:width]] }
              when Hash then value[:width]
              else raise ArgumentError, "border width must be an Integer or Hash"
              end
      width = width.merge(between_children: value[:between]) if value[:between]
      out = {}
      out[:color] = Color.coerce(value[:color]) unless value[:color].nil?
      out[:width] = width unless width.empty?
      defaults ? border_defaults(out) : out
    end

    BORDER_SIDES = %i[left right top bottom].freeze
    BORDER_DEFAULT_WIDTH = BORDER_SIDES.to_h { |side| [side, 1] }.freeze

    # Fills in a border declaration's omitted color (white) and outside width
    # (1 on each side, if no side was given).
    def border_defaults(border)
      width = border[:width] || {}
      has_sides = BORDER_SIDES.any? { |side| width.key?(side) }
      return border if has_sides && border.key?(:color)

      { color: Color.coerce(:white) }.merge(border, width: has_sides ? width : BORDER_DEFAULT_WIDTH.merge(width))
    end

    # floating: { to: :parent | :root | :element, parent: id, offset: [x, y],
    #             expand: [w, h], z: 1, attach: [element_point, parent_point],
    #             pointer: :capture | :passthrough, clip: :none | :attached_parent }
    # `parent:` takes any id box() takes (see #parent_id). With `to: :element`
    # the parent may be declared before or after the floating element, but it
    # must be declared in the same frame (else Core::LayoutError, naming the
    # parent). Two exceptions to "either order": `clip: :attached_parent`
    # needs the parent declared first, and a parent that is itself inside
    # another floating element must come first or the floating element needs
    # a higher `z:` (else it is placed by the parent's previous-frame position).
    def floating(value, resolve_id = nil)
      check_keys!(value, FLOATING_KEYS, "floating")
      out = { attach_to: value.fetch(:to, :parent) }
      out[:attach_to] = :element_with_id if out[:attach_to] == :element
      out[:parent_id] = parent_id(value[:parent], resolve_id) if value[:parent]
      out[:offset] = value[:offset] if value[:offset]
      out[:expand] = value[:expand] if value[:expand]
      out[:z_index] = value[:z] if value[:z]
      if value[:attach]
        element, parent = value[:attach]
        out[:attach_points] = { element: element, parent: parent }
      end
      out[:pointer_capture_mode] = value[:pointer] if value[:pointer]
      out[:clip_to] = value[:clip] if value[:clip]
      out
    end

    # Integer clay id (Clay_FloatingElementConfig.parentId) for a floating
    # parent: an Integer, a { id: } Hash, a Core::Structs::ElementId, or a
    # named id (Symbol/String/Array, as box() takes) via `resolve_id`.
    def parent_id(parent, resolve_id = nil)
      case parent
      when Integer then parent
      when Hash then parent.fetch(:id) { raise ArgumentError, "floating parent Hash needs an :id, got #{parent.inspect}" }
      when Core::Structs::ElementId then parent.to_h[:id]
      when Symbol, String, Array
        unless resolve_id
          raise ArgumentError, "floating parent #{parent.inspect} is a named id, which can only be resolved " \
                               "while building a layout; in a Style use an Integer or ui.element_id(#{parent.inspect})"
        end
        resolve_id.call(parent)
      else raise ArgumentError, "bad floating parent #{parent.inspect} (expected an element id)"
      end
    end

    # clip: true | :vertical | :horizontal | { horizontal:, vertical:, child_offset: }
    def clip(value)
      case value
      when true then { horizontal: true, vertical: true }
      when :vertical then { vertical: true }
      when :horizontal then { horizontal: true }
      when Hash then value
      else raise ArgumentError, "bad clip #{value.inspect}"
      end
    end

    def check_keys!(opts, allowed, what)
      opts.each_key { |k| raise_unknown_keys(opts, allowed, what) unless allowed.include?(k) }
    end

    def raise_unknown_keys(opts, allowed, what)
      unknown = opts.keys.reject { |k| allowed.include?(k) }
      raise ArgumentError, "unknown #{what} option(s) #{unknown.map(&:inspect).join(', ')} " \
                           "(valid: #{allowed.to_a.join(', ')})"
    end

    # Values under these keys are user objects passed through clay untouched;
    # never merge into them.
    OPAQUE_KEYS = %i[user_data image_data custom_data].freeze

    # Recursive merge where `b` wins; used to layer styles and overrides.
    # A sizing axis (sizing: { width:, height: }) is replaced whole, never
    # merged: changing its type must not keep the old size.
    def deep_merge(a, b)
      a.merge(b) do |key, x, y|
        next y unless x.is_a?(Hash) && y.is_a?(Hash) && !OPAQUE_KEYS.include?(key)

        key == :sizing ? x.merge(y) : deep_merge(x, y)
      end
    end
  end
end
