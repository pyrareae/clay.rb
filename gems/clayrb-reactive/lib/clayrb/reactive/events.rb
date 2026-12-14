# frozen_string_literal: true

module Clayrb
  module Reactive
    # What event handlers receive. Handlers may also take no arguments.
    #
    #     type     :click :press :release :enter :leave :drag :wheel :key
    #     x, y     pointer position (pointer events)
    #     dx, dy   drag: distance from where it started; wheel: scroll amount
    #     phase    drag: :start, :move or :end
    #     clicks   click: 1, 2 for a double click, ...
    #     key      key: a Symbol (:enter, :up, :tab, :a with ctrl, ...) or nil
    #     char     key: typed text (a String) or nil
    #     mods     key: Array of :shift, :ctrl, :alt
    #     target   id of the element the event started at (as given to `box`)
    #     current  id of the element whose handler is running
    class Event
      attr_reader :type, :x, :y, :dx, :dy, :phase, :clicks, :key, :char, :mods, :target
      attr_accessor :current

      def initialize(type, x: nil, y: nil, dx: 0, dy: 0, phase: nil, clicks: 0, key: nil, char: nil, mods: [],
                     target: nil)
        @type = type
        @x = x
        @y = y
        @dx = dx
        @dy = dy
        @phase = phase
        @clicks = clicks
        @key = key
        @char = char
        @mods = mods
        @target = target
        @stopped = false
      end

      # Don't pass this event on to enclosing elements (or app-level handlers).
      def stop! = @stopped = true
      def stopped? = @stopped

      def shift? = @mods.include?(:shift)
      def ctrl? = @mods.include?(:ctrl)
      def alt? = @mods.include?(:alt)

      def inspect
        fields = %i[x y dx dy phase clicks key char target].filter_map do |f|
          v = instance_variable_get(:"@#{f}")
          "#{f}=#{v.inspect}" unless v.nil? || v == 0
        end
        fields << "mods=#{@mods.inspect}" unless @mods.empty?
        "#<#{self.class.name} #{@type} #{fields.join(' ')}>"
      end
    end

    # Elements that declared handlers in the last frame, as a tree, and
    # pointer/key dispatch over it. Owned by an App.
    #
    # Dispatch uses the last *completed* frame, the same layout clay hit
    # tests against, so what's under the pointer and the handlers that run
    # always match what's on screen.
    class Events
      HANDLERS = %i[on_click on_press on_release on_enter on_leave on_drag on_wheel on_key].freeze
      DOUBLE_CLICK_S = 0.4

      # One element with handlers. `parent` is the nearest enclosing element
      # with handlers (or nil).
      Node = Struct.new(:id, :user_id, :handlers, :parent, :depth, :focusable)

      def initialize(app)
        @app = app
        @nodes = {}        # element id (Integer) -> Node, last completed frame
        @building = nil    # same, for the frame being built
        @stack = []
        @auto = 0
        @over = {}         # element ids under the pointer (all elements)
        @x = @y = nil
        @down = false
        @press = nil
        @drag = nil
        @last_click = nil  # [element id, time, count]
      end

      # @api private (frame lifecycle, used by App)
      def begin_frame
        @building = {}
        @stack.clear
        @auto = 0
      end

      def end_frame
        @nodes = @building
        @building = nil
      end

      def abort_frame
        @building = nil
        @stack.clear
      end

      # @api private (used by Builder)
      def next_auto_id = [:__reactive, @auto += 1]

      def push(id, user_id, handlers, focusable)
        parent = @stack.last
        node = Node.new(id, user_id, handlers, parent, parent ? parent.depth + 1 : 0, focusable)
        @building[id] = node
        @stack << node
      end

      def pop = @stack.pop

      # Focusable element ids of the last frame, in declaration order.
      def focusables = @nodes.each_value.select(&:focusable).map(&:id)

      def node(id) = @nodes[id]

      # Is any element under the pointer at all (with or without handlers)?
      def over?(id) = @over.key?(id)

      # Feeds a pointer sample: hover changes, press/release/click and drags.
      # Returns true if the set of hovered elements changed.
      def pointer(x, y, down, now)
        ids = @app.ui.pointer_over_ids.map { |h| h[:id] }
        over = ids.to_h { |i| [i, true] }
        hover_changed = over != @over
        old_over = @over
        @over = over
        moved = x != @x || y != @y
        @x = x
        @y = y
        target = deepest(ids)

        if hover_changed
          old_over.each_key { |i| notify(@nodes[i], :on_leave, Event.new(:leave, x: x, y: y)) unless over.key?(i) }
          over.each_key { |i| notify(@nodes[i], :on_enter, Event.new(:enter, x: x, y: y)) unless old_over.key?(i) }
        end

        pressed = down && !@down
        released = !down && @down
        @down = down

        if pressed
          press(target, x, y)
        elsif @drag && moved
          drag(:move, x, y)
        end
        release(target, x, y, now) if released
        hover_changed
      end

      def wheel(dx, dy)
        target = deepest(@over.keys)
        event = Event.new(:wheel, x: @x, y: @y, dx: dx, dy: dy, target: target&.user_id)
        bubble(target, :on_wheel, event)
        event
      end

      # Key events go to the focused element and bubble up from there.
      def key(focused_id, event)
        bubble(focused_id && @nodes[focused_id], :on_key, event)
        event
      end

      def dragging? = !@drag.nil?

      private

      def press(target, x, y)
        @press = target
        bubble(target, :on_press, Event.new(:press, x: x, y: y, target: target&.user_id))
        if (node = chain(target).find { |n| n.handlers[:on_drag] })
          @drag = { handler: node.handlers[:on_drag], user_id: node.user_id, x0: x, y0: y,
                    target: target.user_id }
          drag(:start, x, y)
        end
        focusable = chain(target).find(&:focusable)
        @app.focus_element(focusable&.id)
      end

      def release(target, x, y, now)
        bubble(target, :on_release, Event.new(:release, x: x, y: y, target: target&.user_id))
        if @drag
          drag(:end, x, y)
          @drag = nil
        end
        press = @press
        @press = nil
        return unless press && @over.key?(press.id) # released away from where it was pressed: no click

        press = @nodes[press.id] || press # this frame's handlers, if it's still there
        count = 1
        if (last = @last_click) && last[0] == press.id && now - last[1] < DOUBLE_CLICK_S
          count = last[2] + 1
        end
        @last_click = [press.id, now, count]
        bubble(press, :on_click, Event.new(:click, x: x, y: y, clicks: count, target: press.user_id))
      end

      def drag(phase, x, y)
        d = @drag
        event = Event.new(:drag, x: x, y: y, dx: x - d[:x0], dy: y - d[:y0], phase: phase, target: d[:target])
        event.current = d[:user_id]
        call(d[:handler], event)
      end

      # The registered element under the pointer that's nested deepest.
      def deepest(ids)
        best = nil
        ids.each do |i|
          node = @nodes[i] or next
          best = node if best.nil? || node.depth > best.depth
        end
        best
      end

      def chain(node)
        return [] unless node

        out = []
        while node
          out << node
          node = node.parent
        end
        out
      end

      def bubble(node, type, event)
        while node && !event.stopped?
          if (handler = node.handlers[type])
            event.current = node.user_id
            call(handler, event)
          end
          node = node.parent
        end
      end

      def notify(node, type, event)
        return unless node && (handler = node.handlers[type])

        event.current = node.user_id
        call(handler, event)
      end

      def call(handler, event)
        handler.arity.zero? ? handler.call : handler.call(event)
      end
    end
  end
end
