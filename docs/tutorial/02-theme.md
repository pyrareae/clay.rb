---
title: "2. A theme"
description: "Todo tutorial, step 2: name colors, sizes and styles with Clayrb::Theme."
---

# 2. A theme

The layout from step 1 repeats itself: `"#7f849c"` three times, a radius of
`6` four times, and every row has the same long list of options. A
[`Clayrb::Theme`](api:Clayrb::Theme) gives these things names.

## Tokens

A theme has four tables: **colors**, **sizes**, **fonts** and **styles**.
Wherever an option takes a color or a size, a Symbol is looked up in the
theme:

```ruby
DARK = Clayrb::Theme.new(
  colors: { base: "#1e1e2e", mantle: "#181825", surface: "#313244", muted: "#7f849c",
            text: "#cdd6f4", accent: "#89b4fa" },
  sizes: { xs: 4, sm: 8, md: 12, lg: 16, radius: 6, body: 15, title: 26 },
  ...
)

c.box(:list, bg: :base, radius: :radius, padding: :xs)   # tokens instead of values
```

Name tokens after what they're *for* (`muted`, `accent`), not what they look
like (`gray`, `blue`). In [step 8](08-finishing.md) a light theme gives the
same names other values, and the layout won't change at all.

## Styles

A [`Clayrb::Style`](api:Clayrb::Style) bundles options. Styles in the theme's
`styles:` table are used by name, as the second argument to `box` (or
`text`):

```ruby
styles: {
  row: Clayrb::Style.new(width: :grow, gap: :md, padding: [:sm, :md], align_y: :center, radius: :radius),
  title: Clayrb::Style.text(size: :title, color: :accent),
}

c.box([:row, i], :row) { ... }   # id, then the theme's :row style
c.text "todos", :title
```

Keyword options after a style override it, so `c.box(:x, :row, bg: :surface)`
is a row with a different background.

Styles are converted to clay's C structs once (per theme), so they're faster
than the same options written inline, which matters for rows in a long list.

## Using the theme

Hand the theme to the app with `app_options: { theme: DARK }`. Every frame is
then built with it:

```ruby
Clayrb::Reactive::Web.run(app_options: { theme: DARK }) do |c|
  ...
end
```

## The whole program

The layout is the same as step 1, but it reads as what it *is* now:

```ruby run height=360
require "clayrb/reactive/web"

DARK = Clayrb::Theme.new(
  colors: { base: "#1e1e2e", mantle: "#181825", surface: "#313244", surface_hi: "#45475a",
            muted: "#7f849c", text: "#cdd6f4", accent: "#89b4fa", done: "#a6e3a1", danger: "#f38ba8" },
  sizes: { xs: 4, sm: 8, md: 12, lg: 16, radius: 6, body: 15, title: 26 },
  styles: {
    screen: Clayrb::Style.new(width: :grow, height: :grow, direction: :column, padding: :lg, gap: :md,
                              bg: :mantle, text: { color: :text, size: :body }),
    title: Clayrb::Style.text(size: :title, color: :accent),
    muted: Clayrb::Style.text(color: :muted),
    field: Clayrb::Style.new(width: :grow, padding: [:sm, :md], radius: :radius, bg: :base,
                             border: { color: :surface, width: 1 }),
    list: Clayrb::Style.new(width: :grow, height: :grow, direction: :column, gap: :xs, padding: :xs,
                            bg: :base, radius: :radius),
    row: Clayrb::Style.new(width: :grow, gap: :md, padding: [:sm, :md], align_y: :center, radius: :radius),
    check: Clayrb::Style.new(width: 18, height: 18, radius: 4, align: :center,
                             border: { color: :muted, width: 2 }),
    button: Clayrb::Style.new(padding: [:xs, :sm], radius: :radius)
  }
)

TODOS = ["Buy milk", "Write the tutorial", "Water the plants"].freeze

Clayrb::Reactive::Web.run(app_options: { theme: DARK }) do |c|
  c.box(:screen, :screen) do
    c.box(:header, width: :grow, align_y: :center) do
      c.text "todos", :title
    end

    c.box(:field, :field) do
      c.text "What needs doing?", :muted
    end

    c.box(:list, :list, scroll: :vertical) do
      TODOS.each_with_index do |title, i|
        c.box([:row, i], :row) do
          c.box([:check, i], :check)
          c.text title
        end
      end
    end

    c.box(:footer, width: :grow, align_y: :center) do
      c.text "#{TODOS.size} items left", :muted
    end
  end
end
```

`c.box(:screen, :screen)` is the id `:screen` *and* the theme style
`:screen`. The first Symbol is always the id. To use a theme style without an
id, pass `nil` first: `c.box(nil, :check)`.

Try changing `accent:` or `radius:` in the theme and running it again.

**Learn more:** [Styles](../guide/styles.md) and
[Themes](../guide/themes.md).

[Next: the model →](03-model.md)
