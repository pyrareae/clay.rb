# frozen_string_literal: true

require_relative "test_helper"

class SignalTest < SignalsTest
  def test_read_write
    s = signal(1)
    assert_equal 1, s.value
    assert_equal 1, s.()
    s.value = 2
    assert_equal 2, s.peek
    assert_equal 3, s.update { _1 + 1 }
    assert_equal 4, s.set(4)
  end

  def test_effect_runs_now_and_on_change
    s = signal(1)
    seen = []
    effect { seen << s.value }
    s.value = 2
    s.value = 2 # equal: no re-run
    assert_equal [1, 2], seen
  end

  def test_equals_false_always_notifies
    s = signal(1, equals: false)
    runs = 0
    effect { s.value; runs += 1 }
    s.value = 1
    assert_equal 2, runs
  end

  def test_mutate_notifies
    list = signal([])
    sizes = []
    effect { sizes << list.value.size }
    list.value << 1 # silent
    list.mutate { _1 << 2 }
    assert_equal [0, 2], sizes
  end

  def test_peek_and_untrack_do_not_track
    a = signal(1)
    b = signal(1)
    runs = 0
    effect do
      a.peek
      untrack { b.value }
      runs += 1
    end
    a.value = 2
    b.value = 2
    assert_equal 1, runs
  end

  def test_signal_is_callable_as_proc
    s = signal(5)
    assert_equal [5], [nil].map { s.() }
    assert_equal 5, s.to_proc.call
  end
end

class ComputedTest < SignalsTest
  def test_lazy_and_cached
    a = signal(1)
    calls = 0
    c = computed { calls += 1; a.value * 2 }
    assert_equal 0, calls
    assert_equal 2, c.value
    assert_equal 2, c.value
    assert_equal 1, calls
    a.value = 5
    assert_equal 1, calls # still lazy
    assert_equal 10, c.value
    assert_equal 2, calls
  end

  def test_equal_result_stops_propagation
    a = signal(1)
    parity = computed { a.value.even? }
    runs = 0
    effect { parity.value; runs += 1 }
    a.value = 3 # parity still false
    assert_equal 1, runs
    a.value = 4
    assert_equal 2, runs
  end

  def test_diamond_runs_effect_once
    a = signal(1)
    b = computed { a.value + 1 }
    c = computed { a.value * 2 }
    seen = []
    effect { seen << b.value + c.value }
    a.value = 2
    assert_equal [4, 7], seen
  end

  def test_dynamic_dependencies
    flag = signal(true)
    a = signal("a")
    b = signal("b")
    calls = 0
    c = computed { calls += 1; flag.value ? a.value : b.value }
    effect { c.value }
    assert_equal 1, calls
    b.value = "B" # not a dependency yet
    assert_equal 1, calls
    flag.value = false
    assert_equal "B", c.value
    a.value = "A" # no longer a dependency
    assert_equal 2, calls
  end

  def test_receives_previous_value
    a = signal(1)
    c = computed { |prev| (prev || 0) + a.value }
    assert_equal 1, c.value
    a.value = 2
    assert_equal 3, c.value
  end

  def test_errors_are_cached_until_a_source_changes
    a = signal(0)
    calls = 0
    c = computed { calls += 1; 10 / a.value }
    assert_raises(ZeroDivisionError) { c.value }
    assert_raises(ZeroDivisionError) { c.value }
    assert_equal 1, calls
    a.value = 2
    assert_equal 5, c.value
  end

  def test_self_read_is_a_cycle
    c = nil
    c = computed { c.value }
    assert_raises(S::CycleError) { c.value }
  end
end

class EffectTest < SignalsTest
  def test_dispose_stops
    s = signal(1)
    runs = 0
    e = effect { s.value; runs += 1 }
    e.dispose
    s.value = 2
    assert_equal 1, runs
  end

  def test_cleanup_runs_before_rerun_and_on_dispose
    s = signal(1)
    log = []
    e = effect do
      v = s.value
      log << "run #{v}"
      on_cleanup { log << "clean #{v}" }
    end
    s.value = 2
    e.dispose
    assert_equal ["run 1", "clean 1", "run 2", "clean 2"], log
  end

  def test_nested_effects_are_owned_and_recreated
    outer = signal(1)
    inner = signal(1)
    inner_runs = 0
    effect do
      outer.value
      effect { inner.value; inner_runs += 1 }
    end
    outer.value = 2 # disposes the first inner effect, creates another
    inner.value = 2 # only the live inner effect runs
    assert_equal 3, inner_runs
  end

  def test_batch_coalesces
    a = signal(1)
    b = signal(1)
    seen = []
    effect { seen << a.value + b.value }
    batch do
      a.value = 2
      b.value = 2
    end
    assert_equal [2, 4], seen
  end

  def test_write_inside_effect_triggers_others
    a = signal(1)
    b = signal(0)
    seen = []
    effect { b.value = a.value * 10 }
    effect { seen << b.value }
    a.value = 2
    assert_equal [10, 20], seen
  end

  def test_self_feeding_effect_settles_or_raises
    a = signal(0)
    effect { a.value = a.value + 1 if a.value < 5 }
    assert_equal 5, a.peek

    b = signal(0)
    assert_raises(S::CycleError) { effect { b.value = b.value + 1 } }
  end

  def test_scheduler_replaces_rerun
    s = signal(1)
    scheduled = 0
    e = effect(scheduler: ->(_) { scheduled += 1 }) { s.value }
    s.value = 2
    s.value = 3 # already dirty: not scheduled again
    assert_equal 1, scheduled
    assert e.dirty?
    assert_equal 3, e.run
    refute e.dirty?
    s.value = 4
    assert_equal 2, scheduled
  end

  def test_write_before_read_during_run_is_not_stale
    s = signal(1)
    scheduled = 0
    e = S::Effect.new(scheduler: ->(_) { scheduled += 1 }, defer: true) { s.value }
    e.run
    # a later run that first writes s, then reads it (like a parent setting
    # a child's prop before the child renders)
    runner = S::Effect.new(scheduler: ->(_) { scheduled += 1 }, defer: true) do
      s.value = 7
      s.value
    end
    runner.run
    assert_equal 1, scheduled # only `e` (which read s earlier) was notified
    runner.run
    s.value = 8
    assert_equal 2, scheduled # runner itself is subscribed (and was clean)
  end

  def test_read_then_write_during_run_is_stale
    s = signal(1)
    scheduled = 0
    e = S::Effect.new(scheduler: ->(_) { scheduled += 1 }, defer: true) do
      v = s.value
      s.value = v + 1 if v < 3
      v
    end
    e.run
    assert_equal 1, scheduled
    assert e.dirty?
  end

  def test_errors_propagate_after_other_effects_run
    s = signal(1)
    seen = []
    effect { raise "boom" if s.value == 2 }
    effect { seen << s.value }
    assert_raises(RuntimeError) { s.value = 2 }
    assert_equal [1, 2], seen
  end
end

class WatchTest < SignalsTest
  def test_watch_signal
    s = signal(1)
    seen = []
    w = watch(s) { |new, old| seen << [new, old] }
    s.value = 2
    s.value = 3
    w.dispose
    s.value = 4
    assert_equal [[2, 1], [3, 2]], seen
  end

  def test_immediate
    s = signal(1)
    seen = []
    watch(s, immediate: true) { |new, old| seen << [new, old] }
    assert_equal [[1, nil]], seen
  end

  def test_getter_and_array_sources
    a = signal(1)
    b = signal(2)
    sums = []
    pairs = []
    watch(-> { a.value + b.value }) { |sum| sums << sum }
    watch([a, b]) { |pair| pairs << pair }
    batch do
      a.value = 2
      b.value = 1
    end
    assert_empty sums # sum unchanged
    assert_equal [[2, 1]], pairs
  end

  def test_callback_is_untracked_and_cleaned_up
    s = signal(1)
    other = signal(1)
    log = []
    watch(s) do |v|
      other.value
      log << "call #{v}"
      on_cleanup { log << "clean #{v}" }
    end
    other.value = 2 # callback reads aren't tracked
    s.value = 2
    s.value = 3
    assert_equal ["call 2", "clean 2", "call 3"], log
  end
end

class ScopeTest < SignalsTest
  def test_scope_disposes_everything
    s = signal(1)
    runs = 0
    cleaned = false
    sc = scope do
      effect { s.value; runs += 1 }
      on_cleanup { cleaned = true }
    end
    sc.dispose
    s.value = 2
    assert_equal 1, runs
    assert cleaned
  end

  def test_scope_owned_by_parent_scope
    inner = nil
    outer = scope { inner = scope }
    outer.dispose
    assert inner.disposed?
  end

  def test_root_returns_value_and_is_detached
    s = signal(1)
    runs = 0
    root_scope = nil
    outer = scope do
      root do |r|
        root_scope = r
        effect { s.value; runs += 1 }
      end
    end
    outer.dispose
    s.value = 2
    assert_equal 2, runs
    root_scope.dispose
    s.value = 3
    assert_equal 2, runs
    assert_equal 42, root { 42 }
  end

  def test_on_cleanup_outside_owner_is_nil
    assert_nil on_cleanup {}
  end
end

class StoreTest < SignalsTest
  def test_per_key_tracking
    st = reactive(count: 0, name: "a")
    runs = 0
    effect { st.count; runs += 1 }
    st.name = "b"
    st.count += 1
    assert_equal 2, runs
    assert_equal 1, st[:count]
  end

  def test_nested_and_to_h
    st = reactive(user: { name: "Ada" })
    names = []
    effect { names << st.user.name }
    st.user.name = "Grace"
    assert_equal %w[Ada Grace], names
    assert_equal({ user: { name: "Grace" } }, st.to_h)
  end

  def test_new_keys_notify_key_readers
    st = reactive
    seen = []
    effect { seen << st[:late] }
    st[:late] = 1
    assert_equal [nil, 1], seen
    assert_equal [:late], st.keys
  end

  def test_mutate_and_missing
    st = reactive(items: [])
    sizes = []
    effect { sizes << st.items.size }
    st.mutate(:items) { _1 << 1 }
    assert_equal [0, 1], sizes
    assert_raises(NoMethodError) { st.nope }
  end
end

class AttrsTest < SignalsTest
  class Todo
    extend Clayrb::Signals::Attrs

    signal_attr :title, default: ""
    signal_attr(:tags) { [] }
    computed_attr(:label) { "#{title} (#{tags.size})" }
  end

  def test_attrs
    t = Todo.new
    labels = []
    effect { labels << t.label }
    t.title = "x"
    t.tags = %w[a b]
    assert_equal [" (0)", "x (0)", "x (2)"], labels
    refute_same Todo.new.tags, t.tags
    assert_kind_of S::Signal, t.title_signal
  end

  def test_computed_attr_survives_owner_disposal
    t = Todo.new
    sc = scope { t.label }
    sc.dispose
    t.title = "y"
    assert_equal "y (0)", t.label
  end
end
