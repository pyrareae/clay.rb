# frozen_string_literal: true

module Clayrb
  module Reactive
    # A reactive clayrb application: a UI, a root layout, and everything that
    # decides when to draw.
    #
    #     app = Clayrb::Reactive::App.new(width: 80, height: 24, measure_text: renderer) do |c|
    #       c.render Counter
    #     end
    #     # or: App.new(..., root: Counter, props: { label: "x" })
    #
    #     loop do
    #       feed input: app.pointer(x, y, down:), app.wheel(dx, dy), app.key(:enter), app.text("a")
    #       app.tick                                    # timers, posted blocks
    #       draw(app.frame) if app.dirty?
    #       wait for input, at most app.next_timeout seconds
    #     end
    #
    # The hosts (Clayrb::Reactive::Terminal, Clayrb::Reactive::Raylib) run
    # this loop for you.
    #
    # The frame is one tracked effect: it re-runs only after a signal it read
    # changed, or when input changed what's under the pointer, the window
    # size, focus, or an element's bounds read with `c.bounds`.
    #
    # Single-threaded, like Clayrb::Signals: from other threads use #post.
    class App
      # Clay_UpdateScrollContainers moves content 10 units per unit of delta.
      CLAY_SCROLL_SCALE = 10.0

      attr_reader :ui, :events, :components, :root_scope, :provides

      # Called (from any thread) when the app needs a frame or has posted
      # work, so a host blocked waiting for input can wake up.
      attr_accessor :on_wake

      # @param root [Class, nil] a Component to render as the root, with `props`
      # @param clock [#call] seconds, monotonic (injectable for tests)
      # @param ui_options passed to Clayrb::UI.new (e.g. max_elements:)
      def initialize(width:, height:, measure_text:, root: nil, props: {},
                     clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) }, **ui_options, &block)
        raise ArgumentError, "give a root component or a block, not both" if root && block
        raise ArgumentError, "give a root component (root:) or a layout block" unless root || block

        @ui = UI.new(width: width, height: height, measure_text: measure_text, builder: Builder, **ui_options)
        @ui.builder.app = self
        @layout = block || ->(c) { c.render(root, **props) }
        @clock = clock
        @events = Events.new(self)
        @components = Components.new(self)
        @root_scope = Signals::Scope.new(parent: nil)
        @timers = Timers.new
        @posted = Thread::Queue.new
        @key_handlers = []
        @provides = {}
        @numeric_ids = {}.compare_by_identity

        @focus = Signals::Signal.new(nil)
        @layout_tick = Signals::Signal.new(0, equals: false)
        @measured = {}
        @in_frame = false
        @dirty = true
        @quit = false
        @frames = 0
        @last_frame_at = nil
        @scroll = [0, 0]
        @pointer = nil # last [x, y, down]

        @frame_effect = Signals::Effect.new(scheduler: ->(_) { invalidate! }, defer: true, parent: @root_scope) do
          @ui.layout(&@layout)
        end
      end

      def now = @clock.call
      def width = @ui.width
      def height = @ui.height
      def frames = @frames

      # --- frames ----------------------------------------------------------

      # Does the screen need redrawing?
      def dirty? = @dirty

      # Ask for a frame (from the UI thread; from others use #post).
      def invalidate!
        return if @dirty

        @dirty = true
        @on_wake&.call
      end

      # Builds a frame and returns its render commands (valid until the next
      # frame). Then unmounts components that weren't rendered and runs
      # on_mount for new ones.
      def frame
        t = now
        dt = @last_frame_at ? (t - @last_frame_at).clamp(0.0, 0.25) : 0.0
        @last_frame_at = t
        # clay multiplies scroll deltas by 10; ours are in layout units.
        @ui.scroll(@scroll[0] / CLAY_SCROLL_SCALE, @scroll[1] / CLAY_SCROLL_SCALE, dt: dt)
        @scroll = [0, 0]

        @dirty = false # a write the frame reads after reading it sets this again
        @events.begin_frame
        @components.begin_frame
        @measured.clear
        @in_frame = true
        begin
          commands = @frame_effect.run
        rescue StandardError
          @events.abort_frame
          @components.abort_frame
          raise
        ensure
          @in_frame = false
        end
        @frames += 1
        @events.end_frame
        dispatch { @components.end_frame }
        recheck_bounds
        rehover
        commands
      end

      # Same as #frame; lets an App stand in for a Clayrb::UI in frame loops
      # like Clayrb::Raylib::Window#step (the block is ignored).
      def layout(&) = frame

      def resize(width, height)
        return if width == @ui.width && height == @ui.height

        @ui.resize(width, height)
        invalidate!
      end

      # Drops clay's text measurement cache (e.g. after fonts were reloaded).
      def reset_measure_cache
        @ui.reset_measure_cache
        invalidate!
      end

      # Element bounds from the last frame (see Builder#bounds). Tracked when
      # called while building a frame.
      def bounds(id)
        box = @ui.bounds(id)
        if @in_frame
          @layout_tick.value
          @measured[id] = box
        end
        box
      end

      # --- input -----------------------------------------------------------

      # Feeds the pointer position (in layout units) and button state.
      # Dispatches enter/leave, press/release/click and drag events against
      # the last frame. Call it whenever the pointer moves or the button
      # changes.
      def pointer(x, y, down: false)
        @ui.pointer(x, y, down: down)
        @pointer = [x, y, down]
        changed = dispatch { @events.pointer(x, y, down, now) }
        invalidate! if changed
        self
      end

      # Feeds mouse wheel movement in layout units (positive dy: content
      # moves down, i.e. the wheel turned up). Fires on_wheel, then scrolls clay scroll containers
      # unless a handler stopped the event.
      def wheel(dx, dy)
        return self if dx.zero? && dy.zero?

        event = dispatch { @events.wheel(dx, dy) }
        unless event.stopped?
          @scroll = [@scroll[0] + dx, @scroll[1] + dy]
          invalidate!
        end
        self
      end

      # Feeds a key press: `key` is a Symbol (:enter, :up, :tab, :a, ...),
      # `char` typed text, `mods` an Array of :shift/:ctrl/:alt. Goes to the
      # focused element's on_key, bubbling up, then to App#on_key handlers;
      # if nobody stopped it, Tab / Shift+Tab move focus. Returns the Event.
      def key(key = nil, char: nil, mods: [])
        event = Event.new(:key, key: key, char: char, mods: mods)
        dispatch do
          @events.key(@focus.peek, event)
          @key_handlers.dup.each do |handler|
            break if event.stopped?

            handler.arity.zero? ? handler.call : handler.call(event)
          end
          focus_step(event.shift? ? -1 : 1) if key == :tab && !event.stopped?
        end
        event
      end

      # Feeds typed text (one character or more).
      def text(char) = key(nil, char: char)

      # Registers an app-wide key handler, run after the focused element's.
      # Inside a component's setup it's removed when the component unmounts.
      # Returns the handler.
      def on_key(&handler)
        @key_handlers << handler
        Signals.on_cleanup { @key_handlers.delete(handler) }
        handler
      end

      # --- focus -----------------------------------------------------------

      # Moves keyboard focus to an element (by id as given to `box`), or
      # clears it with nil.
      def focus(id)
        focus_element(id.nil? ? nil : numeric_id(id))
      end

      # Is the element focused? Tracked.
      def focused?(id) = @focus.value == numeric_id(id)

      # Numeric id of the focused element, or nil. Tracked.
      def focused_element = @focus.value

      # @api private
      def focus_element(numeric)
        @focus.value = numeric
      end

      # --- timers and threads -------------------------------------------------

      # Runs the block once after `seconds`. Returns a Timer (#cancel).
      def after(seconds, &block) = schedule(seconds, &block)

      # Runs the block every `seconds`. Returns a Timer (#cancel).
      def every(seconds, &block) = schedule(seconds, interval: seconds, &block)

      # @api private (lower level than after/every)
      def schedule(seconds, interval: nil, on_done: nil, &block)
        raise ArgumentError, "a timer needs a block" unless block
        raise ArgumentError, "interval must be positive" if interval && !interval.positive?

        timer = @timers.add(Timer.new(now + seconds, interval, block, on_done))
        @on_wake&.call
        timer
      end

      # Runs the block on the UI thread at the next #tick. Safe to call from
      # any thread.
      def post(&block)
        @posted << block
        @on_wake&.call
        self
      end

      # Runs posted blocks and due timers. Call once per loop iteration.
      def tick
        dispatch do
          until @posted.empty?
            block = begin
              @posted.pop(true)
            rescue ThreadError
              nil
            end
            block&.call
          end
          @timers.run_due(now)
        end
        self
      end

      # How long a host may wait for input before something is due: 0 if a
      # frame or posted work is pending, nil if nothing is scheduled.
      def next_timeout
        return 0.0 if @dirty || !@posted.empty?

        due = @timers.next_due
        due && [due - now, 0.0].max
      end

      # --- misc --------------------------------------------------------------

      # Makes `value` available to every component's #inject.
      def provide(key, value)
        @provides[key] = value
      end

      # Ask the host to stop.
      def quit! = @quit = true
      def quit? = @quit

      # Unmounts every component and stops every effect.
      def dispose
        @components.dispose_all
        @root_scope.dispose
      end

      # @api private: element id (Symbol, Array, ...) -> clay's Integer id
      def numeric_id(id)
        struct = @ui.element_id(id)
        @numeric_ids.clear if @numeric_ids.size > Clayrb::Builder::ID_CACHE_LIMIT
        @numeric_ids[struct] ||= struct.to_h[:id]
      end

      private

      # Handlers run untracked, batched (so many writes cause one re-run).
      def dispatch(&block)
        Signals.batch { Signals.untrack(&block) }
      end

      # Tab order: declaration order of focusable elements.
      def focus_step(direction)
        ids = @events.focusables
        return if ids.empty?

        index = ids.index(@focus.peek)
        @focus.value = if index.nil?
                         direction.positive? ? ids.first : ids.last
                       else
                         ids[(index + direction) % ids.size]
                       end
      end

      # The new layout may have moved elements under a pointer that stayed
      # put: hit test again, so hover state (and enter/leave) catch up.
      def rehover
        return unless @pointer

        x, y, down = @pointer
        @ui.pointer(x, y, down: down)
        changed = dispatch { @events.pointer(x, y, down, now) }
        invalidate! if changed
      end

      # Bounds read with #bounds during the frame that changed in its layout
      # mean the frame is stale: draw another.
      def recheck_bounds
        return if @measured.empty?

        changed = @measured.any? { |id, box| @ui.bounds(id) != box }
        @measured.clear
        @layout_tick.notify if changed
      end
    end
  end
end
