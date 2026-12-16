---
title: Themes
description: Design tokens for colors, sizes and fonts, named styles, and switching themes at runtime.
---

# Themes

clay has no idea of a theme: every element carries concrete colors and
sizes. A [`Clayrb::Theme`](api:Clayrb::Theme) adds **tokens**, names that
options can use instead of values. A theme decides what each name means:

```ruby
DARK = Clayrb::Theme.new(
  colors: { surface: "#313244", text: "#cdd6f4", accent: :blue },   # :blue aliases a built-in color
  sizes:  { sm: 6, md: 12, radius: 8 },
  fonts:  { mono: 1 },
  styles: { card: Clayrb::Style.new(bg: :surface, padding: :md, radius: :radius),
            code: Clayrb::Style.text(font: :mono, color: :accent) }
)

ui = Clayrb::UI.new(width: 800, height: 600, measure_text: renderer, theme: DARK)
ui.layout do |c|
  c.box(:card, :card, gap: :sm) do            # the theme's :card style, a size token
    c.text "puts 1", :code                    # the theme's :code text style
  end
end
```

## Where tokens work

A Symbol in these places is looked up in the theme:

| kind | options |
|---|---|
| colors | `bg:`, `border: { color: }`, text `color:` |
| sizes | `padding:` (also inside `[...]` and `{...}`), `gap:`, `radius:`, fixed `width:`/`height:`, border widths, text `size:`, `spacing:`, `line_height:` |
| fonts | text `font:` |
| styles | the style argument of `box` and `text`, `hover:`, `text:` |

`:grow` and `:fit` keep their meaning in `width:` and `height:`. The sizing
helpers (`grow(min: ...)`) and floating offsets take numbers only. Use
`c.theme.size(:md)` there.

A token can name another token of the same kind (`accent: :blue`), so
semantic names can point at palette entries. Every theme inherits
`Clayrb::Theme::DEFAULT`, whose colors are the built-in names (`:red`,
`:white`, ...), so code without a theme works unchanged.

## Variants with `merge`

`theme.merge(...)` makes a child theme: its tokens on top of the parent's,
everything else inherited. A light variant only needs new colors:

```ruby
LIGHT = DARK.merge(colors: { surface: "#dce0e8", text: "#4c4f69", accent: "#1e66f5" })
```

## Switching themes

`ui.theme = LIGHT` switches from the next frame on. `c.with_theme(theme) { }`
builds part of the tree with another theme, like a dark sidebar in a light
app. Both are cheap: a style compiles once per theme it's used with, not once
per frame.

Here the whole page is built inside `with_theme`, and the theme comes from a
signal (see [Reactive components](reactive.md)), so clicking the button
switches it:

```ruby run height=280
require "clayrb/reactive/web"

DARK = Clayrb::Theme.new(
  colors: { base: "#1e1e2e", surface: "#313244", text: "#cdd6f4", muted: "#9399b2",
            accent: "#89b4fa", accent_hover: "#b4befe", on_accent: "#1e1e2e" },
  sizes: { sm: 6, md: 12, lg: 16, radius: 8, title: 20 },
  fonts: { mono: 1 },
  styles: {
    page: Clayrb::Style.new(width: :grow, height: :grow, direction: :column, padding: :lg, gap: :md, bg: :base,
                            text: { color: :text, size: 15 }),
    card: { width: :grow, padding: :md, gap: :sm, direction: :column, bg: :surface, radius: :radius },
    button: Clayrb::Style.new(padding: [:sm, :md], radius: :radius, bg: :accent, text: { color: :on_accent }),
    code: Clayrb::Style.text(font: :mono, color: :accent)
  }
)
LIGHT = DARK.merge(colors: { base: "#eff1f5", surface: "#dce0e8", text: "#4c4f69", muted: "#6c6f85",
                             accent: "#1e66f5", accent_hover: "#7287fd", on_accent: "#eff1f5" })

class ThemeDemo < Clayrb::Reactive::Component
  def setup
    @dark = signal(true)
  end

  def render(c)
    c.with_theme(@dark.value ? DARK : LIGHT) do
      c.box(:page, :page) do
        c.box(:card, :card) do
          c.text "Themes", size: :title
          c.text "Tokens say what a value is for; the theme decides what it is.", color: :muted
          c.text "c.box(:card, :card, gap: :sm)", :code
        end
        c.box(id(:toggle), :button, hover: { bg: :accent_hover }, on_click: -> { @dark.value = !@dark.value }) do
          c.text @dark.value ? "Switch to light" : "Switch to dark"
        end
      end
    end
  end
end

Clayrb::Reactive::Web.run(root: ThemeDemo, fonts: ["system-ui, sans-serif", "ui-monospace, monospace"])
```

Font tokens are font ids, and what an id means is up to the renderer. The
browser host takes a list of CSS font families (`fonts:` above, so `mono: 1`
is the second), raylib a list of font files, and the terminal has one font.

## Sizes per renderer

Units differ between renderers: pixels in raylib and the browser, character
cells in a terminal. Putting sizes in a theme lets one layout serve both:

```ruby
PIXELS = Clayrb::Theme.new(sizes: { sm: 4, md: 8, row: 28, body: 16 }, colors: { ... }, styles: { ... })
CELLS  = PIXELS.merge(sizes: { sm: 0, md: 1, row: 1, body: 1 })
```

The repository's `examples/file_browser/theme.rb` does this for a file
browser that runs in both.

## Inspecting a theme

`theme.color(:accent)`, `theme.size(:md)`, `theme.font(:mono)` and
`theme.style(:card)` look tokens up, following aliases and parents.
`theme.tokens(:colors)` lists the names a theme can resolve. An unknown token
raises `Clayrb::Theme::UnknownToken`, with the known names in the message.
