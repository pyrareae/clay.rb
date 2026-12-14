# frozen_string_literal: true

module Clayrb
  module Reactive
    # Clayrb::Builder plus event handlers on elements and stateful components.
    # Used by App; you get it as the `c` in layouts.
    #
    #     c.box(:save, BUTTON, on_click: -> { save }) { c.text "Save" }
    #     c.box(:field, focusable: true, focus: { border: { color: :blue } },
    #                   on_key: ->(e) { input(e) })
    #     c.render Counter, key: item.id, label: item.name
    class Builder < Clayrb::Builder
      attr_accessor :app

      # Like Clayrb::Builder#box, plus:
      #
      #     on_click:   pressed and released over this element (Event#clicks
      #                 counts double clicks)
      #     on_press:, on_release:   pointer button down / up over it
      #     on_enter:, on_leave:     pointer moved onto / off it (no bubbling)
      #     on_drag:    pressed here, then moved: phase :start, :move, :end,
      #                 dx/dy from the start; keeps coming while the button is
      #                 down, wherever the pointer goes
      #     on_wheel:   mouse wheel over it; Event#stop! keeps the wheel from
      #                 scrolling clay scroll containers
      #     on_key:     key or text input while it (or a focusable element
      #                 inside it) has focus
      #     focusable:  a press focuses it, Tab cycles through focusables
      #     focus:      options Hash applied on top while it has focus (like
      #                 hover:)
      #
      # Handlers take an Event or no arguments. Pointer events bubble from
      # the innermost element to its ancestors until one calls Event#stop!.
      #
      # Elements with handlers but no id get one generated from their
      # position; give focusable elements an id so focus survives changes in
      # the layout.
      def box(id = nil, style = nil, on_click: nil, on_press: nil, on_release: nil, on_enter: nil, on_leave: nil,
              on_drag: nil, on_wheel: nil, on_key: nil, focusable: false, focus: nil, **opts, &block)
        unless on_click || on_press || on_release || on_enter || on_leave || on_drag || on_wheel || on_key ||
               focusable || focus
          return super(id, style, **opts, &block)
        end

        id, style = nil, id if style.nil? && id.is_a?(Clayrb::Style)
        events = @app.events
        id ||= events.next_auto_id
        numeric = @app.numeric_id(id)
        if focus && @app.focused_element == numeric
          raise ArgumentError, "focus: takes an options Hash" unless focus.is_a?(Hash)

          opts = opts.empty? ? focus : Declaration.deep_merge(opts, focus)
        end
        handlers = {}
        handlers[:on_click] = on_click if on_click
        handlers[:on_press] = on_press if on_press
        handlers[:on_release] = on_release if on_release
        handlers[:on_enter] = on_enter if on_enter
        handlers[:on_leave] = on_leave if on_leave
        handlers[:on_drag] = on_drag if on_drag
        handlers[:on_wheel] = on_wheel if on_wheel
        handlers[:on_key] = on_key if on_key
        events.push(numeric, id, handlers, focusable)
        begin
          super(id, style, **opts, &block)
        ensure
          events.pop
        end
      end
      alias el box

      # Renders a component. Reactive::Component classes keep their instance
      # (and state) across frames; `key:` tells siblings of the same class
      # apart (e.g. list items). Anything else renders as in Clayrb::Builder.
      def render(component, key: nil, **props, &children)
        if component.is_a?(Class) && component < Component
          @app.components.render(self, component, key, props, children)
        else
          props[:key] = key unless key.nil?
          super(component, **props, &children)
        end
      end

      # Does this element have keyboard focus? (Tracked: the frame re-renders
      # when focus moves.)
      def focused?(id) = @app.focused?(id)

      # The element's bounds from the last frame, tracked: if they're
      # different after this frame, another frame is drawn. For layouts that
      # depend on their own size (e.g. how many rows fit).
      def bounds(id) = @app.bounds(id)
    end
  end
end
