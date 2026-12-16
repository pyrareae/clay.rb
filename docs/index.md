---
title: clayrb
nav_title: Introduction
description: Ruby UI layouts with clay, drawn in a terminal, a raylib window or the browser, with reactive components on top.
---

# clayrb

<p class="lead">Ruby bindings for <a href="https://github.com/nicbarker/clay">clay</a>, a fast, single-header UI layout library, with a block DSL for building layouts, renderers for the terminal, a raylib window and the browser, and a reactive component layer on top.</p>

This page runs Ruby. The example below is a real clayrb program running in
[ruby.wasm](https://github.com/ruby/ruby.wasm) in your browser. Edit it and
press **Run** (or <kbd>Ctrl</kbd>+<kbd>Enter</kbd> in the editor):

```ruby run height=200
require "clayrb/reactive/web"

class Counter < Clayrb::Reactive::Component
  def setup
    @count = signal(0)
  end

  def render(c)
    c.box(:root, width: :grow, height: :grow, direction: :column, align: :center, gap: 12,
                 text: { color: "#cdd6f4", size: 18 }) do
      c.text "Clicked #{@count.value} times"
      c.box(id(:button), padding: [8, 16], radius: 6, bg: "#89b4fa", hover: { bg: "#b4befe" },
                         on_click: -> { @count.value += 1 }) do
        c.text "Click me", color: "#1e1e2e"
      end
    end
  end
end

Clayrb::Reactive::Web.run(root: Counter)
```

The same `Counter` runs unchanged in a terminal (`Clayrb::Reactive::Terminal.run`)
or a desktop window (`Clayrb::Reactive::Raylib.run`). Only the host changes.

## How it fits together

clay is an *immediate mode* layout engine: every frame, your code declares the
whole tree of boxes and text, clay works out where everything goes, and hands
back a flat list of *render commands* (rectangles, borders, text, images,
clipping) for a renderer to draw. clayrb is split into small gems along those
lines:

| gem | module | what it is |
|---|---|---|
| `clayrb-core` | `Clayrb::Core` | C extension: clay itself, bindings generated from `clay.h` |
| `clayrb` | `Clayrb::UI` | the block DSL, styles, themes, components |
| `clayrb-terminal` | `Clayrb::Terminal` | ANSI / plain-text renderer |
| `clayrb-raylib` | `Clayrb::Raylib` | raylib window renderer |
| `clayrb-web` | `Clayrb::Web` | `<canvas>` renderer for Ruby in ruby.wasm |
| `clayrb-signals` | `Clayrb::Signals` | signals, computeds, effects (works without clay) |
| `clayrb-reactive` | `Clayrb::Reactive` | stateful components, event handlers, on-demand frames |

Renderers never depend on the DSL, and the DSL never depends on a renderer:
they meet at clayrb-core's render commands and a `measure_text` callable that
tells clay how big a piece of text is. So the same layout code draws anywhere.

## Where to go next

<div class="cards">
  <a href="guide/layout.html"><strong>Guide</strong><span>Boxes, sizing, styles, components, themes and reactivity, one topic per page.</span></a>
  <a href="tutorial/index.html"><strong>Tutorial</strong><span>Build a todo app step by step, using every piece along the way.</span></a>
  <a href="api/index.html"><strong>API reference</strong><span>Every class and option, generated from the source.</span></a>
</div>

## Installing

clayrb lives in one repository with a gem per directory under `gems/`.
Building clayrb-core needs a C compiler.

```sh
git clone https://github.com/pyrareae/clay.rb && cd clay.rb
bundle install
bundle exec rake compile                        # builds the clayrb-core extension
bundle exec ruby examples/reactive_todo.rb      # a raylib window (--terminal for a TUI)
```

To use it from your own project, point Bundler at the repository. `glob:`
picks up every gem in it:

```ruby
# Gemfile
git "https://github.com/pyrareae/clay.rb", glob: "gems/*/*.gemspec" do
  gem "clayrb"            # the DSL (and clayrb-core)
  gem "clayrb-terminal"   # a renderer, or clayrb-raylib
  gem "clayrb-reactive"   # optional: components and signals
end
```

To run clayrb in your own web page, see [Running it](guide/hosts.md#in-the-browser).
