# frozen_string_literal: true

module FileBrowser
  # Palette (Catppuccin Mocha, like the dashboard demo) and per-renderer metrics.
  module Theme
    # Colors are pre-coerced: Clayrb::Color.coerce re-parses hex strings on
    # every use, which made per-row bg:/color: overrides ~2.5x slower.
    BASE = Clayrb::Color["#1e1e2e"]
    MANTLE = Clayrb::Color["#181825"]
    CRUST = Clayrb::Color["#11111b"]
    SURFACE0 = Clayrb::Color["#313244"]
    SURFACE1 = Clayrb::Color["#45475a"]
    SURFACE2 = Clayrb::Color["#585b70"]
    OVERLAY = Clayrb::Color["#7f849c"]
    SUBTEXT = Clayrb::Color["#a6adc8"]
    TEXT = Clayrb::Color["#cdd6f4"]
    BLUE = Clayrb::Color["#89b4fa"]
    LAVENDER = Clayrb::Color["#b4befe"]
    GREEN = Clayrb::Color["#a6e3a1"]
    YELLOW = Clayrb::Color["#f9e2af"]
    PEACH = Clayrb::Color["#fab387"]
    RED = Clayrb::Color["#f38ba8"]
    PINK = Clayrb::Color["#f5c2e7"]
    TEAL = Clayrb::Color["#94e2d5"]
    MAUVE = Clayrb::Color["#cba6f7"]

    SELECTED = Clayrb::Color["#3b4261"]
    HOVER = Clayrb::Color["#2a2b3d"]
    ZEBRA = Clayrb::Color["#1b1b29"]

    # [badge label, color] per Category.
    ICONS = {
      directory: ["DIR", BLUE],
      image: ["IMG", PINK],
      text: ["TXT", GREEN],
      archive: ["ARC", YELLOW],
      audio: ["AUD", MAUVE],
      video: ["VID", MAUVE],
      executable: ["EXE", PEACH],
      file: ["---", OVERLAY]
    }.freeze
    LINK_ICON = ["LNK", TEAL].freeze
    BROKEN_ICON = ["ERR", RED].freeze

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
  end
end
