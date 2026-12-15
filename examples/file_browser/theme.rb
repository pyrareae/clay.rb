# frozen_string_literal: true

module FileBrowser
  # The look: a Clayrb::Theme with the palette (Catppuccin Mocha, like the
  # dashboard demo) and named styles, plus per-renderer metrics. Views refer
  # to tokens (`bg: :mantle`, `c.text "x", :muted`); Theme.for(metrics) adds
  # the renderer's sizes as tokens (`gap: :u`, `width: :icon_w`).
  module Theme
    PALETTE = Clayrb::Theme.new(
      name: :mocha,
      colors: {
        base: "#1e1e2e", mantle: "#181825", crust: "#11111b",
        surface0: "#313244", surface1: "#45475a", surface2: "#585b70",
        overlay: "#7f849c", subtext: "#a6adc8", text: "#cdd6f4",
        # These replace Clayrb::Color::NAMED's red, green, ... in this theme.
        blue: "#89b4fa", lavender: "#b4befe", green: "#a6e3a1", yellow: "#f9e2af", peach: "#fab387",
        red: "#f38ba8", pink: "#f5c2e7", teal: "#94e2d5", mauve: "#cba6f7",
        # Semantic names, aliasing the palette.
        selected: "#3b4261", hover: "#2a2b3d", zebra: "#1b1b29",
        accent: :blue, error: :red, directory: :blue, hidden: :overlay
      },
      styles: {
        root: Clayrb::Style.new(width: :grow, height: :grow, direction: :column, bg: :crust),
        panel: Clayrb::Style.new(direction: :column, bg: :base, radius: :radius, padding: :u, gap: :half,
                                 border: { color: :surface0, width: 1 }),
        button: Clayrb::Style.new(padding: [:quarter, :u], radius: :radius, bg: :surface0, align_y: :center),
        button_active: Clayrb::Style.new(bg: :surface1),
        crumb: Clayrb::Style.new(padding: [:quarter, :half], radius: :radius, align_y: :center),
        row: Clayrb::Style.new(width: :grow, height: :row_h, direction: :row, align_y: :center,
                               padding: [0, :u], gap: :u),
        header_cell: Clayrb::Style.new(height: :grow, align_y: :center),

        text: Clayrb::Style.text(color: :text, size: :text),
        muted: Clayrb::Style.text(color: :subtext, size: :small),
        dim: Clayrb::Style.text(color: :overlay, size: :small),
        title: Clayrb::Style.text(color: :lavender, size: :title),
        badge: Clayrb::Style.text(size: :small),
        mono: Clayrb::Style.text(color: :text, size: :small, font: :mono, wrap: :none),
        mono_muted: Clayrb::Style.text(color: :surface2, size: :small, font: :mono, wrap: :none),
        status: Clayrb::Style.text(color: :subtext, size: :small),
        accent: Clayrb::Style.text(color: :accent, size: :text),
        error: Clayrb::Style.text(color: :error, size: :text)
      }
    )

    # [badge label, color token] per Category.
    ICONS = {
      directory: ["DIR", :blue],
      image: ["IMG", :pink],
      text: ["TXT", :green],
      archive: ["ARC", :yellow],
      audio: ["AUD", :mauve],
      video: ["VID", :mauve],
      executable: ["EXE", :peach],
      file: ["---", :overlay]
    }.freeze
    LINK_ICON = ["LNK", :teal].freeze
    BROKEN_ICON = ["ERR", :red].freeze

    def self.icon(entry)
      return BROKEN_ICON if entry.broken_link? || (entry.error && !entry.stat)
      return LINK_ICON if entry.symlink? && !entry.directory?

      ICONS.fetch(entry.category, ICONS[:file])
    end

    # Sizes in layout units. The raylib renderer works in logical pixels, the
    # terminal in character cells - this is the only renderer-specific input
    # to the view (plus the media adapter).
    Metrics = Struct.new(:u, :row_h, :text, :small, :title, :icon_w, :size_w, :date_w, :label_w,
                         :mono_font, :radius, :scrollbar_w, :side_ratio, :side_min, :list_min,
                         :cell_aspect, :line_no_w, :info_lines, keyword_init: true)

    RAYLIB = Metrics.new(
      u: 8, row_h: 24, text: 16, small: 13, title: 15, icon_w: 36, size_w: 76, date_w: 126, label_w: 74,
      mono_font: 1, radius: 6, scrollbar_w: 8, side_ratio: 0.42, side_min: 300, list_min: 380,
      cell_aspect: 1.0, line_no_w: 40, info_lines: 1
    ).freeze

    TERMINAL = Metrics.new(
      u: 1, row_h: 1, text: 1, small: 1, title: 1, icon_w: 4, size_w: 9, date_w: 16, label_w: 9,
      mono_font: 0, radius: 0, scrollbar_w: 1, side_ratio: 0.4, side_min: 28, list_min: 40,
      cell_aspect: 2.0, line_no_w: 4, info_lines: 1
    ).freeze

    SIZE_TOKENS = %i[u row_h text small title icon_w size_w date_w label_w radius scrollbar_w line_no_w].freeze

    # PALETTE plus the renderer's sizes (and mono font) as tokens; one Theme
    # per Metrics, so its styles compile once.
    def self.for(metrics)
      (@themes ||= {})[metrics] ||= PALETTE.merge(
        sizes: SIZE_TOKENS.to_h { |k| [k, metrics[k]] }.merge(half: metrics.u / 2, quarter: metrics.u / 4),
        fonts: { mono: metrics.mono_font }
      )
    end
  end
end
