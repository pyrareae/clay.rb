# frozen_string_literal: true

module FileBrowser
  # Styles depend on the renderer's metrics, so they're built once per Metrics.
  class Styles
    include Theme

    def self.for(metrics) = (@cache ||= {})[metrics] ||= new(metrics)

    attr_reader :root, :panel, :panel_title, :button, :button_active, :crumb, :row, :header_cell,
                :text, :muted, :dim, :title, :badge, :mono, :mono_muted, :status, :accent, :error

    def initialize(m)
      u = m.u
      @root = Clayrb::Style.new(width: :grow, height: :grow, direction: :column, bg: CRUST)
      @panel = Clayrb::Style.new(direction: :column, bg: BASE, radius: m.radius,
                                 padding: u, gap: u / 2, border: { color: SURFACE0, width: 1 })
      @button = Clayrb::Style.new(padding: [u / 4, u], radius: m.radius, bg: SURFACE0, align_y: :center)
      @button_active = @button + { bg: SURFACE1 }
      @crumb = Clayrb::Style.new(padding: [u / 4, u / 2], radius: m.radius, align_y: :center)
      @row = Clayrb::Style.new(width: :grow, height: m.row_h, direction: :row, align_y: :center,
                               padding: [0, u], gap: u)
      @header_cell = Clayrb::Style.new(height: :grow, align_y: :center)

      @text = Clayrb::Style.text(color: TEXT, size: m.text)
      @muted = Clayrb::Style.text(color: SUBTEXT, size: m.small)
      @dim = Clayrb::Style.text(color: OVERLAY, size: m.small)
      @title = Clayrb::Style.text(color: LAVENDER, size: m.title)
      @badge = Clayrb::Style.text(size: m.small)
      @mono = Clayrb::Style.text(color: TEXT, size: m.small, font: m.mono_font, wrap: :none)
      @mono_muted = Clayrb::Style.text(color: SURFACE2, size: m.small, font: m.mono_font, wrap: :none)
      @status = Clayrb::Style.text(color: SUBTEXT, size: m.small)
      @accent = Clayrb::Style.text(color: BLUE, size: m.text)
      @error = Clayrb::Style.text(color: RED, size: m.text)
    end
  end

  # Ellipsizes strings to a width using the renderer's text measurement.
  # clay has no text-overflow handling, and clipping each cell instead would
  # hit clay v0.14's hard limit of 10 clip/scroll elements per frame.
  class Truncator
    ELLIPSIS = "\u2026"
    CACHE_LIMIT = 20_000

    # measure: (text, config) -> [w, h]; configs: { name => clay text config }
    def initialize(measure, configs)
      @measure = measure
      @configs = configs
      @cache = {}
    end

    def width(text, style) = @measure.call(text, @configs.fetch(style))[0]

    # mode: :end ("long_file_na…") or :middle ("/usr/li…/file.txt")
    def fit(text, max_width, style, mode: :end)
      max_width = max_width.floor
      key = [text, max_width, style, mode]
      @cache.clear if @cache.size > CACHE_LIMIT
      @cache[key] ||= compute(text, max_width, style, mode)
    end

    private

    def compute(text, max_width, style, mode)
      return text if width(text, style) <= max_width
      return "" if width(ELLIPSIS, style) > max_width

      # Largest n chars (+ ellipsis) that fit, by binary search.
      lo = 0
      hi = text.length
      while lo < hi
        mid = (lo + hi + 1) / 2
        if width(cut(text, mid, mode), style) <= max_width then lo = mid else hi = mid - 1 end
      end
      cut(text, lo, mode)
    end

    def cut(text, n, mode)
      return "#{text[0, n]}#{ELLIPSIS}" if mode == :end

      head = (n + 1) / 2
      tail = n - head
      "#{text[0, head]}#{ELLIPSIS}#{tail.zero? ? '' : text[-tail..]}"
    end
  end

  # The whole window. Each piece is a small component reading from the App.
  class View < Clayrb::Component
    def initialize(app:) = @app = app

    def render(c)
      app = @app
      m = app.metrics
      s = Styles.for(m)
      c.box(:root, s.root) do
        c.render Toolbar, app: app
        c.box(:body, width: :grow, height: :grow, direction: :row, gap: m.u, padding: [0, m.u]) do
          c.render FileList, app: app
          side_w = [(app.ui.width * m.side_ratio).floor, m.side_min].max
          c.box(:side, width: c.grow(min: m.side_min, max: side_w), height: :grow, direction: :column, gap: m.u) do
            c.render PreviewPane, app: app
            c.render InfoPanel, app: app
          end
        end
        c.render StatusBar, app: app
      end
    end
  end

  class Toolbar < Clayrb::Component
    include Theme

    def initialize(app:) = @app = app

    def render(c)
      app = @app
      m = app.metrics
      s = Styles.for(m)
      b = app.browser
      ui = app.ui
      c.box(:toolbar, width: :grow, direction: :row, padding: [m.u / 2, m.u], gap: m.u, align_y: :center) do
        button(c, :up_button, "Up", s)
        button(c, :reload_button, "Reload", s)
        c.box(:crumbs, width: :grow, direction: :row, align_y: :center, bg: MANTLE, radius: m.radius,
                       padding: [m.u / 4, m.u / 2], clip: :horizontal) do
          crumbs = b.breadcrumbs
          crumbs.each_with_index do |(label, _path), i|
            last = i == crumbs.size - 1
            hover = ui.pointer_over?([:crumb, i])
            c.box([:crumb, i], s.crumb, bg: hover ? SURFACE1 : (last ? SURFACE0 : MANTLE)) do
              c.text label, s.text, color: last ? BLUE : TEXT
            end
            c.text "/", s.dim unless i.zero? || last
          end
        end
        button(c, :hidden_button, b.show_hidden? ? "Hidden: on" : "Hidden: off", s)
      end
    end

    private

    def button(c, id, label, s)
      hover = @app.ui.pointer_over?(id)
      c.box(id, hover ? s.button_active : s.button) { c.text label, s.text }
    end
  end

  class FileList < Clayrb::Component
    include Theme

    HEADERS = [[:name, "Name"], [:size, "Size"], [:mtime, "Modified"]].freeze
    # [name, index] ids need an Integer index, so header ids are plain symbols.
    HEADER_IDS = { name: :header_name, size: :header_size, mtime: :header_mtime }.freeze

    def initialize(app:) = @app = app

    def render(c)
      m = @app.metrics
      s = Styles.for(m)
      # Borders are drawn inside the box, so keep 1 unit of padding for them.
      c.box(:list_panel, s.panel, width: c.grow(min: m.list_min), height: :grow, padding: 1, gap: 0) do
        header(c, m, s)
        c.box(:list_area, width: :grow, height: :grow, direction: :row) do
          rows(c, m, s)
          scrollbar(c, m)
        end
      end
    end

    private

    def header(c, m, s)
      listing = @app.browser.listing
      c.box(:list_header, s.row, height: m.row_h, bg: BASE) do
        c.box(width: m.icon_w)
        HEADERS.each do |key, label|
          width = { name: :grow, size: m.size_w, mtime: m.date_w }[key]
          arrow = if listing.sort == key then listing.reverse ? " v" : " ^" else "" end
          hover = @app.ui.pointer_over?(HEADER_IDS[key])
          c.box(HEADER_IDS[key], s.header_cell, width: width, align_x: key == :size ? :right : :left) do
            c.text "#{label}#{arrow}", s.muted, color: hover || listing.sort == key ? BLUE : SUBTEXT
          end
        end
        c.box(width: m.scrollbar_w)
      end
    end

    # Virtualized: only rows intersecting the viewport are declared, and the
    # clip's child_offset shifts them by the sub-row remainder. We manage the
    # scroll offset ourselves (rather than clay's scroll containers) because
    # clayrb has no way to *set* clay's scroll position, which keyboard
    # navigation needs to keep the selection in view.
    def rows(c, m, s)
      b = @app.browser
      range = b.visible_range
      offset = range.first * m.row_h - b.scroll_y
      @name_w = @app.ui.bounds(:header_name)&.dig(:width) || (m.list_min / 2)
      c.box(:list_view, width: :grow, height: :grow, direction: :column,
                        clip: { vertical: true, horizontal: true, child_offset: [0, offset] }) do
        if b.listing.error
          message(c, m, s, "Cannot read directory: #{b.listing.error}", s.error)
        elsif b.size.zero?
          message(c, m, s, b.listing.show_hidden? ? "(empty directory)" : "(no visible entries - try Hidden: on)", s.muted)
        end
        range.each { |i| row(c, m, s, i) }
      end
    end

    def row(c, m, s, i)
      entry = @app.browser.entries[i]
      selected = i == @app.browser.selected
      hover = !selected && @app.ui.pointer_over?([:row, i])
      bg = if selected then SELECTED
           elsif hover then HOVER
           elsif i.odd? then ZEBRA
           else BASE
           end
      label, color = Theme.icon(entry)
      name_color = if entry.directory? then BLUE
                   elsif entry.broken_link? then RED
                   elsif entry.hidden? then OVERLAY
                   else TEXT
                   end
      # Names are ellipsized in Ruby: a clip per row would blow clay's limit of
      # 10 clip elements per frame (see Truncator).
      name = @app.truncator.fit(entry.display_name, @name_w, :text)
      c.box([:row, i], s.row, bg: bg) do
        c.box(width: m.icon_w, align_x: :center) { c.text label, s.badge, color: color }
        c.box(width: :grow) { c.text name, s.text, color: name_color, wrap: :none }
        c.box(width: m.size_w, align_x: :right) { c.text entry.size_label, s.muted, wrap: :none }
        c.box(width: m.date_w) { c.text entry.mtime_label, s.dim, wrap: :none }
      end
    end

    def message(c, m, s, text, style)
      c.box(width: :grow, padding: m.u) { c.text text, style }
    end

    def scrollbar(c, m)
      thumb = @app.thumb
      c.box(:scrollbar, width: m.scrollbar_w, height: :grow, direction: :column, bg: MANTLE) do
        next unless thumb

        top, height = thumb
        c.box(width: :grow, height: top) if top.positive?
        hover = @app.ui.pointer_over?(:thumb)
        c.box(:thumb, width: :grow, height: height, bg: hover ? OVERLAY : SURFACE2, radius: m.scrollbar_w / 2)
      end
    end
  end

  class PreviewPane < Clayrb::Component
    include Theme

    def initialize(app:) = @app = app

    def render(c)
      m = @app.metrics
      s = Styles.for(m)
      preview = @app.preview
      c.box(:preview, s.panel, width: :grow, height: :grow) do
        c.box(width: :grow, direction: :row, gap: m.u) do
          c.text "Preview", s.title
          c.text kind_label(preview), s.dim if preview
        end
        case preview&.kind
        when nil then centered(c, "Nothing selected", s.muted)
        when :image then image(c, m, s, preview)
        when :text then text(c, m, s, preview)
        when :error then centered(c, preview.message, s.error)
        else centered(c, preview.message, s.muted)
        end
      end
    end

    private

    def kind_label(preview)
      case preview.kind
      when :text then "#{preview.lines.size} lines#{' (truncated)' if preview.truncated}"
      when :image then preview.dimensions ? preview.dimensions.join(" x ") : ""
      else ""
      end
    end

    def centered(c, text, style)
      c.box(width: :grow, height: :grow, align: :center) { c.text text, style }
    end

    # Fit-to-pane keeping aspect ratio: grow in both axes (capped at the
    # image's own size) and let clay's aspect_ratio + Y-axis compression shrink
    # whichever side overflows.
    def image(c, m, s, preview)
      img = @app.image_for(preview)
      return centered(c, "Loading...", s.muted) if img.nil?
      return centered(c, img[:error], s.error) if img[:error]

      w = img[:width].to_f
      h = img[:height].to_f / m.cell_aspect
      c.box(:image_area, width: :grow, height: :grow, align: :center, bg: MANTLE, radius: m.radius) do
        c.box(:image, width: c.grow(max: w), height: c.grow(max: h), aspect_ratio: w / h, image: img[:image])
      end
    end

    # Clay's scroll container keeps its offset per element id, and clayrb
    # can't reset it, so each preview gets a fresh id.
    def text(c, m, s, preview)
      lines = preview.lines
      c.box([:text_view, @app.preview_serial], width: :grow, height: :grow, direction: :row, gap: m.u,
                                               bg: MANTLE, radius: m.radius, padding: m.u / 2, scroll: true) do
        c.box(direction: :column, width: m.line_no_w, align_x: :right) do
          lines.each_index { |i| c.text (i + 1).to_s, s.mono_muted }
        end
        c.box(direction: :column) do
          # clay gives "" zero height (and " " too, with raylib measurement), so
          # blank lines use a no-break space to keep both columns aligned.
          lines.each { |line| c.text line.strip.empty? ? "\u00a0" : line, s.mono }
        end
      end
    end
  end

  class InfoPanel < Clayrb::Component
    include Theme

    def initialize(app:) = @app = app

    def render(c)
      m = @app.metrics
      s = Styles.for(m)
      c.box(:info, s.panel, width: :grow) do
        c.text "Info", s.title
        rows = @app.info_rows
        c.text "Nothing selected", s.muted if rows.empty?
        # Panel width from the previous frame, minus padding, border, label, gap.
        panel_w = @app.ui.bounds(:info)&.dig(:width) || m.side_min
        value_w = panel_w - (3 * m.u) - m.label_w - 2
        rows.each_with_index do |(label, value), i|
          c.box([:info_row, i], width: :grow, direction: :row, gap: m.u) do
            c.box(width: m.label_w) { c.text label, s.dim }
            mode = label == "Path" || label == "Link" ? :middle : :end
            c.box(width: :grow) do
              c.text @app.truncator.fit(value, value_w, :small, mode: mode), s.muted,
                     color: label == "Error" ? RED : TEXT, wrap: :none
            end
          end
        end
      end
    end
  end

  class StatusBar < Clayrb::Component
    include Theme

    def initialize(app:) = @app = app

    def render(c)
      app = @app
      m = app.metrics
      s = Styles.for(m)
      b = app.browser
      st = app.stats
      c.box(:status, width: :grow, direction: :row, padding: [m.u / 2, m.u], gap: m.u * 2, bg: MANTLE) do
        dirs = b.listing.directory_count
        c.text "#{b.size} items (#{dirs} dirs, #{b.size - dirs} files)", s.status
        sel = b.selected_entry
        name = sel && app.truncator.fit(sel.display_name, app.ui.width / 4, :small)
        c.text(sel ? "#{b.selected + 1}/#{b.size}  #{name}" : "no selection", s.status, color: TEXT)
        c.box(width: :grow)
        c.text format("scan %.1fms  layout %.2fms  render %.2fms  %d cmds  %.0f fps",
                      b.listing.scan_ms, st.layout_ms, st.render_ms, st.commands, st.fps), s.status, color: GREEN
      end
    end
  end
end
