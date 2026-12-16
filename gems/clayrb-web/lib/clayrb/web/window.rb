# frozen_string_literal: true

require "js"

module Clayrb
  module Web
    # Calls a ClayrbCanvas (js/clayrb-web.js) for Renderer.
    class JsDrawer
      attr_reader :js

      def initialize(js) = @js = js
      def measure(text, font_id, size, spacing) = @js.call(:measure, text, font_id, size, spacing).to_f
      def draw(numbers, strings, clear) = @js.call(:draw, numbers, strings, clear)
      def register_image(source) = @js.call(:registerImage, source).to_i
      def context = @js[:context]
    end

    # A canvas in the page, its renderer, and its input. Made by
    # Clayrb::Web.window.
    #
    # The browser owns the event loop: nothing here blocks. Input arrives
    # through DOM events (handled as they come), frames through
    # requestAnimationFrame.
    #
    #     window = Clayrb::Web.window("#app")
    #     ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
    #     window.animate(ui) { |c| ... }   # lays out and draws every frame
    #
    # For an event-driven app use Clayrb::Reactive::Web instead, which only
    # draws when something changed.
    class Window
      # Pixels per mouse-wheel "line" (Firefox reports lines for some mice).
      LINE_HEIGHT_PX = 16

      attr_reader :renderer, :canvas, :drawer, :frame_count
      # Multiplier for wheel deltas (which arrive in CSS pixels).
      attr_accessor :scroll_speed

      # @param canvas [String, JS::Object] a CSS selector or a <canvas>
      # @param fonts [Array<String>] CSS font-family lists, index = clay font_id
      # @param background [String, nil] CSS color the canvas is cleared to
      #   (nil: transparent, the page shows through)
      # @param capture_wheel [true, :focused] true: the wheel over the canvas
      #   always goes to the layout (the page never scrolls under it).
      #   :focused: only while the canvas has keyboard focus (it gets it when
      #   clicked), for canvases embedded in a scrolling page.
      # @param renderer_options passed to Renderer.new (line_height:, on_custom:)
      def initialize(canvas = "canvas", fonts: ["system-ui, sans-serif"], background: nil,
                     scroll_speed: 1.0, capture_wheel: true, **renderer_options)
        unless [true, :focused].include?(capture_wheel)
          raise ArgumentError, "capture_wheel: expected true or :focused, got #{capture_wheel.inspect}"
        end

        el = canvas.is_a?(String) ? JS.global[:document].querySelector(canvas) : canvas
        raise ArgumentError, "no canvas matches #{canvas.inspect}" if el.nil? || el == JS::Null

        @canvas = el
        options = { fonts: fonts.map(&:to_s) }
        options[:background] = background if background
        @drawer = JsDrawer.new(JS.global[:ClayrbCanvas].new(@canvas, options.to_js))
        @renderer = Renderer.new(@drawer, **renderer_options)
        @scroll_speed = scroll_speed
        @capture_wheel = capture_wheel
        @listeners = []
        @closed = false
        @frame_count = 0
        @pointer = [0.0, 0.0, false]
        @wheel = [0.0, 0.0]
        @handlers = Hash.new { |h, k| h[k] = [] }
        @frame_requested = false
        @last_frame_at = nil
        # Converted once: requestAnimationFrame is called every frame.
        @frame_callback = ->(_time) { run_frame }.to_js
        listen
      end

      # Logical size: CSS pixels (what layouts are built in).
      def width = @drawer.js[:width].to_f
      def height = @drawer.js[:height].to_f

      # Display scale: device pixels per CSS pixel.
      def scale = @drawer.js[:scale].to_f

      # Last pointer state: [x, y, down].
      def pointer = @pointer

      # Registers input callbacks, called as events arrive:
      #   on(:pointer) { |x, y, down| }   moves and button changes
      #   on(:wheel)   { |dx, dy| }       layout units; positive dy: wheel up
      #   on(:key)     { |sym, mods| }    named keys, Ctrl/Alt + letters
      #   on(:text)    { |string| }       typed text
      #   on(:resize)  { |width, height| }
      #   on(:image)   { }                an image finished loading
      def on(event, &block)
        raise ArgumentError, "on(#{event.inspect}) needs a block" unless block

        @handlers[event] << block
        block
      end

      # Builds and draws `ui` every animation frame (feeding it the window
      # size, pointer and wheel first), with the block as the layout.
      # Returns self; the loop runs until #stop.
      # @param ui [#layout, #resize, #pointer, #scroll] e.g. a Clayrb::UI
      def animate(ui, &block)
        @animating = -> { step(ui, &block) }
        request_frame
        self
      end

      def stop
        @animating = nil
      end

      # Detaches from the page for good: stops frames, removes the DOM
      # listeners, the ResizeObserver and the hidden text input. The canvas
      # keeps its last frame. Stop a reactive host (Host#stop) before
      # closing its window.
      def close
        return if @closed

        @closed = true
        @animating = nil
        @on_frame = nil
        @listeners.each { |target, type, fn| target.removeEventListener(type, fn) }
        @listeners.clear
        @resize_observer&.disconnect
        @resize_observer = nil
        @drawer.js.call(:destroy)
      end

      def closed? = @closed

      # Does the canvas have keyboard focus?
      def focused? = @drawer.js.call(:hasFocus) == JS::True

      # One frame of #animate, for loops of your own.
      def step(ui, &block)
        ui.resize(width, height)
        ui.pointer(@pointer[0], @pointer[1], down: @pointer[2])
        t = now
        dt = @last_frame_at ? (t - @last_frame_at).clamp(0.0, 0.25) : 0.0
        @last_frame_at = t
        # clay multiplies scroll deltas by 10.
        ui.scroll(@wheel[0] / 10.0, @wheel[1] / 10.0, dt: dt)
        @wheel = [0.0, 0.0]
        render(ui.layout(&block))
      end

      # Draws render commands now.
      def render(commands)
        @renderer.render(commands)
        @frame_count += 1
      end

      # Calls the block on the next animation frame (once, however often
      # it's asked for before then). #animate uses this; event-driven
      # hosts call it when they have something to draw.
      def request_frame(&block)
        @on_frame = block if block
        return if @frame_requested || @closed

        @frame_requested = true
        JS.global.requestAnimationFrame(@frame_callback)
      end

      # Runs the block after `seconds` (a setTimeout). Returns its id.
      def timeout(seconds, &block)
        JS.global.setTimeout(->(*) { block.call }, (seconds * 1000).ceil).to_i
      end

      def clear_timeout(id) = JS.global.clearTimeout(id)

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      # Takes keyboard focus (also done on every click on the canvas).
      def focus = @drawer.js.call(:focus)

      private

      def run_frame
        @frame_requested = false
        return if @closed

        sync_size
        if @animating
          @animating.call
          request_frame
        elsif @on_frame
          @on_frame.call
        end
      end

      def emit(event, *args)
        @handlers[event].each { |h| h.call(*args) }
      end

      def sync_size
        return unless @drawer.js.call(:resize) == JS::True

        @renderer.reset_measure_cache
        emit(:resize, width, height)
      end

      def listen
        @drawer.js[:onImageLoad] = -> { emit(:image) }

        on_dom(@canvas, "pointerdown") do |e|
          @canvas.setPointerCapture(e[:pointerId])
          # Otherwise the click's default action moves focus off the
          # textarea we're about to focus.
          e.preventDefault
          focus
          pointer_event(e, e[:button].to_i.zero? ? true : @pointer[2])
        end
        on_dom(@canvas, "pointerup") { |e| pointer_event(e, e[:button].to_i.zero? ? false : @pointer[2]) }
        on_dom(@canvas, "pointercancel") { |e| pointer_event(e, false) }
        on_dom(@canvas, "pointermove") { |e| pointer_event(e, @pointer[2]) }
        on_dom(@canvas, "wheel", passive: false) do |e|
          next if @capture_wheel == :focused && !focused?

          e.preventDefault
          unit = case e[:deltaMode].to_i
                 when 1 then LINE_HEIGHT_PX
                 when 2 then height
                 else 1.0
                 end
          dx = -e[:deltaX].to_f * unit * @scroll_speed
          dy = -e[:deltaY].to_f * unit * @scroll_speed
          # Shift+wheel scrolls sideways on mice without a horizontal wheel.
          dx, dy = dy, dx if e[:shiftKey] == JS::True && dx.zero?
          @wheel[0] += dx
          @wheel[1] += dy
          emit(:wheel, dx, dy)
        end
        input = @drawer.js[:input]
        on_dom(input, "keydown") { |e| key_event(e) }
        # Text arrives through the textarea, so IMEs, dead keys and paste work.
        on_dom(input, "input") { |e| text_event unless e[:isComposing] == JS::True }
        on_dom(input, "compositionend") { |_| text_event }
        on_dom(JS.global, "resize") { |_| request_frame }
        observer = JS.global[:ResizeObserver].new(->(*) { request_frame })
        observer.observe(@canvas)
        @resize_observer = observer
      end

      def on_dom(target, type, passive: nil, &block)
        options = passive.nil? ? {} : { passive: passive }
        # Converted once, so #close can remove the same function.
        fn = ->(e) { block.call(e) }.to_js
        target.addEventListener(type, fn, options.to_js)
        @listeners << [target, type, fn]
      end

      def pointer_event(e, down)
        x = e[:offsetX].to_f
        y = e[:offsetY].to_f
        @pointer = [x, y, down]
        emit(:pointer, x, y, down)
      end

      # Named keys and Ctrl/Alt shortcuts. Typed text is left to the
      # textarea (see #text_event).
      def key_event(e)
        return if e[:isComposing] == JS::True

        c = Keys.classify(e[:key].to_s, shift: e[:shiftKey] == JS::True, ctrl: e[:ctrlKey] == JS::True,
                                        alt: e[:altKey] == JS::True, meta: e[:metaKey] == JS::True)
        return unless c && c[0] == :key

        e.preventDefault if Keys.prevent_default?(c)
        emit(:key, c[1], c[2])
      end

      def text_event
        text = @drawer.js.call(:takeText).to_s
        text.each_grapheme_cluster { |g| emit(:text, g) unless g.match?(/\A[\r\n]+\z/) } unless text.empty?
      end
    end
  end
end

