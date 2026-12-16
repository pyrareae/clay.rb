---
title: "Tutorial: a todo app"
nav_title: Overview
description: Build a todo app with clayrb step by step, from a static layout to a themed, reactive app with text input, filters and persistence.
---

# Tutorial: a todo app

In this tutorial you'll build a todo app with clayrb, one step at a time:

```text
 ┌──────────────────────────────────────────────┐
 │ todos                                 light  │
 │ ┌──────────────────────────────────────────┐ │
 │ │ What needs doing?                        │ │
 │ └──────────────────────────────────────────┘ │
 │ ┌──────────────────────────────────────────┐ │
 │ │ ☑ Buy milk                               │ │
 │ │ ☐ Write the tutorial             delete  │ │
 │ │ ☐ Water the plants                       │ │
 │ └──────────────────────────────────────────┘ │
 │ 2 items left       all  active  done  clear  │
 └──────────────────────────────────────────────┘
```

Each step is a complete program you can run, edit and break right on the page.

| step | you'll add | you'll learn |
|---|---|---|
| [1. Lay out the screen](01-layout.md) | a static mock-up | boxes, text, sizing, padding, alignment, scrolling |
| [2. A theme](02-theme.md) | named colors, sizes and styles | `Clayrb::Theme`, `Clayrb::Style`, tokens |
| [3. The model](03-model.md) | `Todo` and `Store` classes | signals, computeds, effects, `Signals::Attrs` |
| [4. Components](04-components.md) | `App`, `TodoItem`, `Footer` | reactive components, props, keys, provide/inject |
| [5. Clicks](05-events.md) | toggling, deleting | event handlers, per-component state, bubbling |
| [6. Typing](06-input.md) | a text field for new todos | focus, keys, timers, passing signals down |
| [7. Filters](07-filters.md) | all / active / done | derived state with computeds |
| [8. Finishing touches](08-finishing.md) | a light theme, saving to `localStorage` | `with_theme`, effects for side effects |

You should know some Ruby. You don't need to know clay. The
[guide](../guide/layout.md) covers each topic in more depth, and each step
links to it.

## Where the code runs

Every example here runs in your browser: Ruby 3.4 compiled to WebAssembly
(ruby.wasm), with clayrb's C extension and clay linked in, drawing on a
`<canvas>`. Press **Run** after an edit, or <kbd>Ctrl</kbd>+<kbd>Enter</kbd>
in the editor. Errors show up under the example.

The app uses `Clayrb::Reactive::Web` to run in the browser. In the last step
you'll see what changes to run it in a terminal or a desktop window instead.
Very little does.

Ready? [Lay out the screen →](01-layout.md)
