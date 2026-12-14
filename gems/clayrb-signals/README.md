# clayrb-signals

Fine-grained reactivity for Ruby, modeled on Vue's reactivity API and Solid's
signals. Pure Ruby, no dependencies, and no clay: it's what
[clayrb-reactive](../clayrb-reactive) is built on, but it works anywhere.

```ruby
require "clayrb/signals"
include Clayrb::Signals::Methods # or call Clayrb::Signals.signal(...) etc.

first = signal("Ada")
last  = signal("Lovelace")
full  = computed { "#{first.value} #{last.value}" }   # lazy, cached

effect { puts full.value }        # prints "Ada Lovelace" now...
first.value = "Augusta"           # ...and "Augusta Lovelace" here

batch do                          # one re-run for several writes
  first.value = "Grace"
  last.value = "Hopper"
end

watch(first) { |new, old| puts "#{old} -> #{new}" }  # Vue's watch: changes only
```

| | Vue | Solid | here |
|---|---|---|---|
| writable value | `ref` | `createSignal` | `signal(v)`: `.value`, `.value=`, `.()`, `.peek`, `.update {}`, `.mutate {}` |
| derived value | `computed` | `createMemo` | `computed { }` |
| side effect | `watchEffect` | `createEffect` | `effect { }`, returns an Effect (`#dispose`) |
| watch a source | `watch` | `on` | `watch(src, immediate:) { \|new, old\| }` |
| cleanup | `onWatcherCleanup` | `onCleanup` | `on_cleanup { }` |
| ownership | `effectScope` | `createRoot` | `scope { }`, `root { \|s\| }` |
| reactive object | `reactive` | `createStore` | `reactive(hash)` (a Store) |
| untracked read | `toRaw`/`untrack` | `untrack` | `untrack { }`, `sig.peek` |
| batching | (automatic) | `batch` | `batch { }` |

For model classes, `Clayrb::Signals::Attrs` turns attributes into signals:

```ruby
class Todo
  extend Clayrb::Signals::Attrs
  signal_attr :title, default: ""
  signal_attr(:tags) { [] }                          # fresh default per object
  computed_attr(:label) { "#{title} (#{tags.size})" }
end
```

## Semantics

- **Equality**: a write that's `==` to the current value does nothing.
  `equals: false` makes every write a change; `equals: ->(a, b) { ... }` is
  custom. In-place changes (`list << x`) aren't writes: use `sig.mutate { }`.
- **Glitch-free, push-pull**: a write marks direct readers dirty and
  everything downstream "check". Effects re-run once per batch, after their
  computed sources have been brought up to date. A computed that recomputes
  to an equal value doesn't wake its readers.
- **Ownership**: effects, computeds and cleanups created while an effect,
  computed or scope runs belong to it. They're disposed when it re-runs or is
  disposed (Solid's owner tree).
- **Synchronous**: effects run at the end of the outermost `batch`, or right
  after a write outside any batch. An effect can be given
  `scheduler: ->(effect) { ... }` to be told instead, so you can run it
  later (`effect.run`). clayrb-reactive uses this for frames.
- **Reads before writes**: while an effect or computed runs, a write to a
  signal it hasn't read yet in this run doesn't mark it stale. A write to one
  it already read does.
- **Cycles** (an effect that keeps writing what it reads) raise `CycleError`
  after 100,000 runs, and a computed reading itself raises immediately.
- **Not thread-safe**: use signals from one thread. clayrb-reactive's
  `App#post` hands work over from other threads.
