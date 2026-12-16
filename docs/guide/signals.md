---
title: Signals
description: "clayrb-signals, fine-grained reactivity for Ruby: signals, computeds, effects, watchers, batching and reactive models."
---

# Signals

[clayrb-signals](api:Clayrb::Signals) is a small reactivity library in the
style of Vue's reactivity API and Solid's signals. It's pure Ruby and knows
nothing about clay: it's what [reactive components](reactive.md) are built
on, but it works anywhere.

The examples on this page print instead of drawing, so their output appears
under the code.

## Signals, computeds and effects

- A **signal** holds a value. Reading `.value` inside an effect or computed
  records a dependency, and writing `.value =` notifies whatever depends on it.
- A **computed** is a derived value, recalculated lazily and only when
  something it read changed.
- An **effect** runs a block now, and again whenever something it read
  changes.

```ruby console
include Clayrb::Signals::Methods   # or call Clayrb::Signals.signal(...) etc.

first = signal("Ada")
last  = signal("Lovelace")
full  = computed { "#{first.value} #{last.value}" }

effect { puts "Hello, #{full.value}" }   # runs now...

first.value = "Augusta"                  # ...and again here
last.value = "Lovelace"                  # same value: nothing happens
```

Dependencies are found by running the code, not declared, so they follow
your branches: an effect that reads `a.value` only when `flag.value` is true
stops depending on `a` while it's false.

## Batching

Each write outside a batch runs the effects that depend on it right away.
`batch { }` holds them until the block ends, so several writes cause one
re-run:

```ruby console
include Clayrb::Signals::Methods

x = signal(1)
y = signal(2)
effect { puts "x + y = #{x.value + y.value}" }

x.value = 10        # one run
y.value = 20        # another

batch do            # one run for both
  x.value = 100
  y.value = 200
end
```

Event handlers in clayrb-reactive already run in a batch.

## Watching a value

`watch(source) { |new, old| }` is Vue's `watch`: it calls the block only when
the source changes, with the old value too. The source is a signal, a
computed, an Array of them, or a lambda.

```ruby console
include Clayrb::Signals::Methods

path = signal("/home")
watch(path) { |now, before| puts "#{before} -> #{now}" }

path.value = "/home/ada"
path.value = "/tmp"
```

## Cleanup and disposal

`effect` returns an `Effect`, and `dispose` stops it. `on_cleanup { }` inside
an effect runs before the next run and on disposal, for undoing side effects
(closing a file, cancelling a timer). `scope { }` groups everything created
inside it so it can all be disposed at once.

```ruby console
include Clayrb::Signals::Methods

room = signal("lobby")
fx = effect do
  name = room.value
  puts "join #{name}"
  on_cleanup { puts "leave #{name}" }
end

room.value = "kitchen"
fx.dispose
room.value = "attic"   # no longer watched
```

## In-place changes

A write only counts if the new value isn't `==` to the old one. Changing an
object in place (`list.value << x`) isn't a write at all. Use `mutate`, or
assign a new object:

```ruby console
include Clayrb::Signals::Methods

items = signal([])
effect { puts "#{items.value.size} item(s)" }

items.value << "lost"                    # in place: nobody is told
items.mutate { |list| list << "milk" }   # in place, and notifies
items.value = [*items.value, "eggs"]     # a new array: a normal write
items.update { |list| list.first(1) }    # update: set from the old value
```

`items.peek` reads without recording a dependency, and so does anything
inside `untrack { }`.

## Reactive models

For model classes, [`Clayrb::Signals::Attrs`](api:Clayrb::Signals::Attrs)
turns attributes into signals and derived values into computeds, behind
ordinary reader and writer methods:

```ruby console
class Todo
  extend Clayrb::Signals::Attrs

  signal_attr :title
  signal_attr :done, default: false
  signal_attr(:tags) { [] }   # a block gives each object its own default
  computed_attr(:label) { "#{done ? '[x]' : '[ ]'} #{title}" }

  def initialize(title) = self.title = title
end

todo = Todo.new("Write docs")
Clayrb::Signals.effect { puts todo.label }

todo.done = true
todo.title = "Write more docs"
```

`todo.title_signal` returns the signal behind an attribute, for `watch`.

`reactive(hash)` makes a Hash-like [`Store`](api:Clayrb::Signals::Store)
with one signal per key, so readers depend only on the keys they read:
`state = reactive(count: 0)`, then `state.count += 1`.

## Rules worth knowing

- Effects run synchronously: right after the write, or at the end of the
  outermost `batch`.
- Computeds are lazy: one that nothing reads is never recalculated. A
  computed that recalculates to an equal value doesn't wake its readers.
- An effect that keeps writing to a signal it reads raises
  `Clayrb::Signals::CycleError` instead of looping forever.
- Signals aren't thread-safe. In clayrb-reactive, other threads hand work to
  the UI thread with `app.post { }`.

| | Vue | Solid | clayrb-signals |
|---|---|---|---|
| value | `ref` | `createSignal` | `signal(v)` |
| derived | `computed` | `createMemo` | `computed { }` |
| side effect | `watchEffect` | `createEffect` | `effect { }` |
| watch a source | `watch` | `on` | `watch(src) { \|new, old\| }` |
| cleanup | `onWatcherCleanup` | `onCleanup` | `on_cleanup { }` |
| ownership | `effectScope` | `createRoot` | `scope { }`, `root { \|s\| }` |
| object | `reactive` | `createStore` | `reactive(hash)` |
| untracked read | `toRaw` | `untrack` | `untrack { }`, `sig.peek` |

## What's next

[Reactive components](reactive.md) put signals to work: state in
components, event handlers, and frames that are only drawn when a signal
they read changes.
