# frozen_string_literal: true

require_relative "test_helper"

class FrameTest < ReactiveTest
  def test_frames_only_when_read_signals_change
    count = S.signal(0)
    other = S.signal(0)
    renders = 0
    app do |c|
      renders += 1
      c.box(:root) { c.text "n=#{count.value}" }
    end
    assert app_dirty?
    assert_equal ["n=0"], texts(@app.frame)
    refute app_dirty?

    other.value = 1 # not read by the frame
    refute app_dirty?

    count.value = 1
    assert app_dirty?
    assert_equal ["n=1"], texts(@app.frame)
    assert_equal 2, renders
  end

  def test_on_wake_called_once_per_invalidation
    s = S.signal(0)
    wakes = 0
    app { |c| c.text s.value.to_s }
    @app.frame
    @app.on_wake = -> { wakes += 1 }
    s.value = 1
    s.value = 2
    assert_equal 1, wakes
  end

  def test_resize_invalidates
    app { |c| c.box(:root, width: :grow) }
    @app.frame
    @app.resize(40, 10)
    refute app_dirty?
    @app.resize(50, 10)
    assert app_dirty?
    @app.frame
    assert_equal 50, @app.ui.bounds(:root)[:width]
  end

  def test_bounds_dependent_layout_settles
    seen = []
    app do |c|
      c.box(:root, width: :grow, height: :grow) do
        w = c.bounds(:root)&.dig(:width)
        seen << w
        c.text "w=#{w.to_i}"
      end
    end
    @app.frame
    assert app_dirty?, "bounds changed after the first frame"
    assert_equal ["w=40"], texts(@app.frame)
    refute app_dirty?
    assert_equal [0.0, 40.0], seen # first frame: declared but not laid out yet
  end

  def test_recovers_after_a_frame_raises
    boom = S.signal(false)
    clicks = 0
    app do |c|
      c.box(:b, width: 4, height: 1, on_click: -> { clicks += 1 })
      raise "render failed" if boom.value
    end
    @app.frame
    boom.value = true
    assert_raises(RuntimeError) { @app.frame }
    boom.value = false
    @app.frame
    click(:b)
    assert_equal 1, clicks
  end

  private

  def app_dirty? = @app.dirty?
end

class ComponentTest < ReactiveTest
  class Counter < Clayrb::Reactive::Component
    prop :label, default: "n"
    attr_reader :count

    def setup
      @count = signal(0)
      self.class.log << [:setup, path]
      on_mount { self.class.log << [:mount, path] }
      on_unmount { self.class.log << [:unmount, path] }
    end

    def render(c)
      c.box(id(:button), width: 10, height: 1, on_click: -> { @count.value += 1 }) do
        c.text "#{label}=#{@count.value}"
      end
    end

    def self.log = (@log ||= [])
  end

  def setup
    super
    Counter.log.clear
  end

  def test_state_survives_frames_and_click_updates_it
    app(root: Counter, props: { label: "a" })
    assert_equal ["a=0"], texts(@app.frame)
    counter = @app.components.each.first
    click(counter.id(:button))
    assert @app.dirty?
    assert_equal ["a=1"], texts(@app.frame)
    assert_same counter, @app.components.each.first
  end

  def test_lifecycle_and_keys
    items = S.signal(%w[x y z])
    app do |c|
      c.box(direction: :column) do
        items.value.each { |name| c.render Counter, key: name, label: name }
      end
    end
    @app.frame
    paths = Counter.log.select { _1[0] == :setup }.map(&:last)
    assert_equal 3, paths.size
    assert_equal [:mount], Counter.log.last(3).map(&:first).uniq

    first = @app.components.each.first
    first.count.value = 5
    Counter.log.clear
    items.value = %w[y x] # reorder, drop z
    assert_equal ["y=0", "x=5"], texts(@app.frame)
    assert_equal [:unmount], Counter.log.map(&:first)
  end

  def test_unkeyed_identity_by_position
    show_first = S.signal(true)
    app do |c|
      c.render Counter, label: "a" if show_first.value
      c.render Counter, label: "b"
    end
    @app.frame
    second = @app.components.each.to_a[1]
    show_first.value = false
    @app.frame
    # Without keys, the remaining one takes the first slot: "b" now lives in
    # what was "a"'s instance, and the second slot unmounts.
    assert_equal 1, @app.components.size
    refute_same second, @app.components.each.first
  end

  def test_props_are_reactive_in_setup
    klass = Class.new(Clayrb::Reactive::Component) do
      prop :n
      attr_reader :doubled

      def setup = @doubled = computed { n * 2 }
      def render(c) = c.text(@doubled.value.to_s)
    end
    n = S.signal(1)
    app { |c| c.render klass, n: n.value }
    assert_equal ["2"], texts(@app.frame)
    n.value = 3
    assert_equal ["6"], texts(@app.frame)
    refute @app.dirty?, "setting props before reading them doesn't cause an extra frame"
  end

  def test_unknown_prop_raises
    app { |c| c.render Counter, nope: 1 }
    assert_raises(ArgumentError) { @app.frame }
  end

  def test_duplicate_keys_raise
    app do |c|
      c.render Counter, key: 1
      c.render Counter, key: 1
    end
    assert_raises(R::Error) { @app.frame }
  end

  def test_effects_and_timers_stop_on_unmount
    ticks = 0
    s = S.signal(0)
    effect_runs = 0
    klass = Class.new(Clayrb::Reactive::Component) do
      define_method(:setup) do
        every(1) { ticks += 1 }
        effect { s.value; effect_runs += 1 }
      end
      define_method(:render) { |c| c.text "x" }
    end
    show = S.signal(true)
    app { |c| c.render klass if show.value }
    @app.frame
    @clock.advance(1)
    @app.tick
    assert_equal 1, ticks
    show.value = false
    @app.frame
    @clock.advance(5)
    @app.tick
    s.value = 1
    assert_equal 1, ticks
    assert_equal 1, effect_runs
  end

  def test_provide_inject
    child = Class.new(Clayrb::Reactive::Component) do
      def render(c) = c.text("#{inject(:theme)} #{inject(:app_name)} #{inject(:missing, 'd')}")
    end
    parent = Class.new(Clayrb::Reactive::Component) do
      define_method(:setup) { provide(:theme, "dark") }
      define_method(:render) { |c| c.render child }
    end
    app { |c| c.render parent }
    @app.provide(:app_name, "demo")
    assert_equal ["dark demo d"], texts(@app.frame)
  end

  def test_children_block
    card = Class.new(Clayrb::Reactive::Component) do
      def render(c, &children) = c.box(:card) { children&.call(c) }
    end
    app { |c| c.render(card) { c.text "inside" } }
    assert_equal ["inside"], texts(@app.frame)
  end

  def test_plain_components_still_work
    plain = Class.new(Clayrb::Component) do
      def initialize(label:) = @label = label
      def render(c) = c.text(@label)
    end
    app { |c| c.render plain, label: "plain" }
    assert_equal ["plain"], texts(@app.frame)
  end
end

class EventTest < ReactiveTest
  def test_click_bubbles_and_stop
    log = []
    app do |c|
      c.box(:outer, width: 20, height: 5, on_click: -> { log << :outer }) do
        c.box(:inner, width: 5, height: 2, on_click: ->(e) { log << [:inner, e.target, e.current] })
        c.box(:stopper, width: 5, height: 2, on_click: ->(e) { log << :stopper; e.stop! })
      end
    end
    @app.frame
    click(:inner)
    click(:stopper)
    assert_equal [[:inner, :inner, :inner], :outer, :stopper], log
  end

  def test_click_needs_release_over_same_element
    clicks = 0
    app do |c|
      c.box(direction: :row) do
        c.box(:a, width: 5, height: 1, on_click: -> { clicks += 1 })
        c.box(:b, width: 5, height: 1)
      end
    end
    @app.frame
    @app.pointer(*center(:a), down: true)
    @app.pointer(*center(:b), down: false)
    assert_equal 0, clicks
  end

  def test_double_click
    counts = []
    app { |c| c.box(:a, width: 5, height: 1, on_click: ->(e) { counts << e.clicks }) }
    @app.frame
    click(:a)
    @clock.advance(0.1)
    click(:a)
    @clock.advance(1)
    click(:a)
    assert_equal [1, 2, 1], counts
  end

  def test_enter_leave_and_hover_invalidates
    log = []
    app do |c|
      c.box(direction: :row) do
        c.box(:a, width: 5, height: 1, on_enter: -> { log << :enter }, on_leave: -> { log << :leave })
        c.box(:b, width: 5, height: 1)
      end
    end
    @app.frame
    @app.pointer(*center(:a))
    assert @app.dirty?
    @app.frame
    @app.pointer(*center(:a).then { |x, y| [x + 0.1, y] }) # same element: no frame
    refute @app.dirty?
    @app.pointer(*center(:b))
    assert_equal %i[enter leave], log
  end

  def test_hover_catches_up_when_layout_moves
    shift = S.signal(false)
    entered = []
    app do |c|
      c.box(direction: :row) do
        c.box(width: 5, height: 1) if shift.value
        c.box(:a, width: 5, height: 1, on_enter: -> { entered << :a })
      end
    end
    @app.frame
    @app.pointer(7, 0.5) # nothing there yet
    shift.value = true
    @app.frame
    assert_equal [:a], entered
  end

  def test_drag
    events = []
    app { |c| c.box(:handle, width: 4, height: 2, on_drag: ->(e) { events << [e.phase, e.dx, e.dy] }) }
    @app.frame
    @app.pointer(1, 1, down: true)
    @app.pointer(10, 5, down: true) # leaves the element: still dragging
    @app.pointer(10, 5, down: false)
    assert_equal [[:start, 0, 0], [:move, 9, 4], [:end, 9, 4]], events
  end

  def test_wheel_handler_can_stop_scrolling
    stopped = S.signal(true)
    amounts = []
    app do |c|
      c.box(:list, width: 10, height: 3, scroll: :vertical,
                   on_wheel: ->(e) { amounts << e.dy; e.stop! if stopped.value }) do
        c.box(direction: :column) { 10.times { |i| c.text "row #{i}" } }
      end
    end
    @app.frame
    @app.pointer(*center(:list))
    @app.frame
    @app.wheel(0, -2)
    refute @app.dirty?
    stopped.value = false
    @app.wheel(0, -2)
    assert @app.dirty?
    @app.frame
    assert_equal(-2, @app.ui.scroll_position(:list)[:y], "wheel amounts are layout units")
    assert_equal [-2, -2], amounts
  end

  def test_handlers_write_signals_in_one_batch
    a = S.signal(0)
    b = S.signal(0)
    runs = 0
    S.effect { [a.value, b.value]; runs += 1 }
    app do |c|
      c.box(:x, width: 3, height: 1, on_click: -> { a.value += 1; b.value += 1 })
    end
    @app.frame
    click(:x)
    assert_equal 2, runs
  end
end

class FocusTest < ReactiveTest
  def build_form(log)
    app do |c|
      c.box(:form, direction: :column, on_key: ->(e) { log << [:form, e.key, e.current] }) do
        %i[one two three].each do |name|
          c.box(name, width: 6, height: 1, focusable: true, focus: { bg: :blue },
                      on_key: ->(e) { log << [name, e.key || e.char]; e.stop! if e.key == :enter })
        end
      end
    end
  end

  def test_tab_cycles_and_keys_go_to_focused
    log = []
    build_form(log)
    @app.frame
    @app.key(:tab)
    assert @app.focused?(:one)
    assert @app.dirty?, "focus change re-renders (focus: style)"
    @app.key(:tab)
    @app.key(:tab, mods: [:shift])
    assert @app.focused?(:one)
    @app.text("x")
    @app.key(:enter)
    # Nothing focused for the first Tab; then the focused element sees keys
    # first, its ancestors after, until :enter is stopped.
    assert_equal [[:one, :tab], [:form, :tab, :form], [:two, :tab], [:form, :tab, :form],
                  [:one, "x"], [:form, nil, :form], [:one, :enter]], log
  end

  def test_click_focuses_nearest_focusable
    build_form([])
    @app.frame
    click(:two)
    assert @app.focused?(:two)
    @app.pointer(30, 8, down: true) # empty space: focus is cleared
    @app.pointer(30, 8)
    refute @app.focused?(:two)
  end

  def test_app_key_handlers_run_last
    log = []
    app { |c| c.box(:a, width: 3, height: 1, focusable: true, on_key: ->(e) { log << :a }) }
    @app.on_key { |e| log << [:app, e.key] }
    @app.frame
    @app.key(:x)
    @app.focus(:a)
    @app.key(:y)
    assert_equal [[:app, :x], :a, [:app, :y]], log
  end
end

class TimerTest < ReactiveTest
  def test_after_every_cancel_next_timeout
    app { |c| c.text "x" }
    @app.frame
    log = []
    @app.after(2.5) { log << :after }
    t = @app.every(1) { log << :every }
    assert_equal 1.0, @app.next_timeout
    @clock.advance(1)
    @app.tick
    @clock.advance(1)
    @app.tick
    @clock.advance(0.5)
    @app.tick
    t.cancel
    @clock.advance(5)
    @app.tick
    assert_equal %i[every every after], log
    assert_nil @app.next_timeout
  end

  def test_post_from_thread
    s = S.signal(0)
    app { |c| c.text s.value.to_s }
    @app.frame
    woke = Queue.new
    @app.on_wake = -> { woke << true }
    Thread.new { @app.post { s.value = 42 } }.join
    assert woke.pop
    assert_equal 0.0, @app.next_timeout
    @app.tick
    assert_equal ["42"], texts(@app.frame)
  end
end
