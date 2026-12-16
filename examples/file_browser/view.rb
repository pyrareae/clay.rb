# frozen_string_literal: true

module FileBrowser
  # Ellipsizes strings to a width using the renderer's text measurement.
  # clay has no text-overflow handling; clipping each cell would cut glyphs
  # mid-way, so long names get a trailing (or middle) ellipsis instead.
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
      c.box(:root, :root) do
        c.render Toolbar, app: app
        c.box(:body, width: :grow, height: :grow, direction: :row, gap: :u, padding: [0, :u]) do
          c.render FileList, app: app
          side_w = [(app.ui.width * m.side_ratio).floor, m.side_min].max
          c.box(:side, width: c.grow(min: m.side_min, max: side_w), height: :grow, direction: :column, gap: :u) do
            c.render PreviewPane, app: app
            c.render InfoPanel, app: app
          end
        end
        c.render StatusBar, app: app
      end
    end
  end

  class Toolbar < Clayrb::Component
    def initialize(app:) = @app = app

    def render(c)
      app = @app
      b = app.browser
      c.box(:toolbar, width: :grow, direction: :row, padding: [:half, :u], gap: :u, align_y: :center) do
        button(c, :up_button, "Up")
        button(c, :reload_button, "Reload")
        c.box(:crumbs, width: :grow, direction: :row, align_y: :center, bg: :mantle, radius: :radius,
                       padding: [:quarter, :half], clip: :horizontal) do
          crumbs = b.breadcrumbs
          crumbs.each_with_index do |(label, _path), i|
            last = i == crumbs.size - 1
            c.box([:crumb, i], :crumb, bg: last ? :surface0 : :mantle, hover: { bg: :surface1 }) do
              c.text label, :text, color: last ? :blue : :text
            end
            c.text "/", :dim unless i.zero? || last
          end
        end
        button(c, :hidden_button, b.show_hidden? ? "Hidden: on" : "Hidden: off")
      end
    end

    private

    def button(c, id, label)
      c.box(id, :button, hover: :button_active) { c.text label, :text }
    end
  end

  class FileList < Clayrb::Component
    HEADERS = [[:name, "Name"], [:size, "Size"], [:mtime, "Modified"]].freeze
    HOVER_ROW = { bg: :hover }.freeze

    def initialize(app:) = @app = app

    def render(c)
      m = @app.metrics
      # Borders are drawn inside the box, so keep 1 unit of padding for them.
      c.box(:list_panel, :panel, width: c.grow(min: m.list_min), height: :grow, padding: 1, gap: 0) do
        header(c, m)
        c.box(:list_area, width: :grow, height: :grow, direction: :row) do
          rows(c, m)
          scrollbar(c, m)
        end
      end
    end

    private

    def header(c, m)
      listing = @app.browser.listing
      c.box(:list_header, :row, height: :row_h, bg: :base) do
        c.box(width: :icon_w)
        HEADERS.each do |key, label|
          width = { name: :grow, size: m.size_w, mtime: m.date_w }[key]
          arrow = if listing.sort == key then listing.reverse ? " v" : " ^" else "" end
          hover = @app.ui.pointer_over?([:header, key]) # recolors the text inside, so not hover:
          c.box([:header, key], :header_cell, width: width, align_x: key == :size ? :right : :left) do
            c.text "#{label}#{arrow}", :muted, color: hover || listing.sort == key ? :blue : :subtext
          end
        end
        c.box(width: :scrollbar_w)
      end
    end

    # Virtualized: only rows intersecting the viewport are declared, and the
    # clip's child_offset shifts them by the sub-row remainder. The scroll
    # offset is ours (not a clay scroll container), since clay would need every
    # row declared to size the content - thousands of elements per frame.
    def rows(c, m)
      b = @app.browser
      range = b.visible_range
      offset = range.first * m.row_h - b.scroll_y
      @name_w = @app.ui.bounds([:header, :name])&.dig(:width) || (m.list_min / 2)
      c.box(:list_view, width: :grow, height: :grow, direction: :column,
                        clip: { vertical: true, horizontal: true, child_offset: [0, offset] }) do
        if b.listing.error
          message(c, m, "Cannot read directory: #{b.listing.error}", :error)
        elsif b.size.zero?
          message(c, m, b.listing.show_hidden? ? "(empty directory)" : "(no visible entries - try Hidden: on)", :muted)
        end
        range.each { |i| row(c, m, i) }
      end
    end

    def row(c, m, i)
      entry = @app.browser.entries[i]
      selected = i == @app.browser.selected
      bg = if selected then :selected
           elsif i.odd? then :zebra
           else :base
           end
      label, color = Theme.icon(entry)
      name_color = if entry.directory? then :blue
                   elsif entry.broken_link? then :red
                   elsif entry.hidden? then :overlay
                   else :text
                   end
      name = @app.truncator.fit(entry.display_name, @name_w, :text)
      c.box([:row, i], :row, bg: bg, hover: selected ? nil : HOVER_ROW) do
        c.box(width: :icon_w, align_x: :center) { c.text label, :badge, color: color }
        c.box(width: :grow) { c.text name, :text, color: name_color, wrap: :none }
        c.box(width: :size_w, align_x: :right) { c.text entry.size_label, :muted, wrap: :none }
        c.box(width: :date_w) { c.text entry.mtime_label, :dim, wrap: :none }
      end
    end

    def message(c, m, text, style)
      c.box(width: :grow, padding: :u) { c.text text, style }
    end

    def scrollbar(c, m)
      thumb = @app.thumb
      c.box(:scrollbar, width: :scrollbar_w, height: :grow, direction: :column, bg: :mantle) do
        next unless thumb

        top, height = thumb
        c.box(width: :grow, height: top) if top.positive?
        c.box(:thumb, width: :grow, height: height, bg: :surface2, radius: m.scrollbar_w / 2, hover: { bg: :overlay })
      end
    end
  end

  class PreviewPane < Clayrb::Component
    def initialize(app:) = @app = app

    def render(c)
      m = @app.metrics
      preview = @app.preview
      c.box(:preview, :panel, width: :grow, height: :grow) do
        c.box(width: :grow, direction: :row, gap: :u) do
          c.text "Preview", :title
          c.text kind_label(preview), :dim if preview
        end
        case preview&.kind
        when nil then centered(c, "Nothing selected", :muted)
        when :image then image(c, m, preview)
        when :text then text(c, m, preview)
        when :error then centered(c, preview.message, :error)
        else centered(c, preview.message, :muted)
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
    def image(c, m, preview)
      img = @app.image_for(preview)
      return centered(c, "Loading...", :muted) if img.nil?
      return centered(c, img[:error], :error) if img[:error]

      w = img[:width].to_f
      h = img[:height].to_f / m.cell_aspect
      c.box(:image_area, width: :grow, height: :grow, align: :center, bg: :mantle, radius: :radius) do
        c.box(:image, width: c.grow(max: w), height: c.grow(max: h), aspect_ratio: w / h, image: img[:image])
      end
    end

    # A clay scroll container; App#preview scrolls it back to the top when
    # the previewed file changes.
    def text(c, m, preview)
      lines = preview.lines
      c.box(:text_view, width: :grow, height: :grow, direction: :row, gap: :u,
                        bg: :mantle, radius: :radius, padding: :half, scroll: true) do
        c.box(direction: :column, width: :line_no_w, align_x: :right) do
          lines.each_index { |i| c.text (i + 1).to_s, :mono_muted }
        end
        c.box(direction: :column) do
          # clay gives "" zero height (and " " too, with raylib measurement), so
          # blank lines use a no-break space to keep both columns aligned.
          lines.each { |line| c.text line.strip.empty? ? "\u00a0" : line, :mono }
        end
      end
    end
  end

  class InfoPanel < Clayrb::Component
    def initialize(app:) = @app = app

    def render(c)
      m = @app.metrics
      c.box(:info, :panel, width: :grow) do
        c.text "Info", :title
        rows = @app.info_rows
        c.text "Nothing selected", :muted if rows.empty?
        # Panel width from the previous frame, minus padding, border, label, gap.
        panel_w = @app.ui.bounds(:info)&.dig(:width) || m.side_min
        value_w = panel_w - (3 * m.u) - m.label_w - 2
        rows.each_with_index do |(label, value), i|
          c.box([:info_row, i], width: :grow, direction: :row, gap: :u) do
            c.box(width: :label_w) { c.text label, :dim }
            mode = label == "Path" || label == "Link" ? :middle : :end
            c.box(width: :grow) do
              c.text @app.truncator.fit(value, value_w, :small, mode: mode), :muted,
                     color: label == "Error" ? :red : :text, wrap: :none
            end
          end
        end
      end
    end
  end

  class StatusBar < Clayrb::Component
    def initialize(app:) = @app = app

    def render(c)
      app = @app
      m = app.metrics
      b = app.browser
      st = app.stats
      c.box(:status, width: :grow, direction: :row, padding: [:half, :u], gap: m.u * 2, bg: :mantle) do
        dirs = b.listing.directory_count
        c.text "#{b.size} items (#{dirs} dirs, #{b.size - dirs} files)", :status
        sel = b.selected_entry
        name = sel && app.truncator.fit(sel.display_name, app.ui.width / 4, :small)
        c.text(sel ? "#{b.selected + 1}/#{b.size}  #{name}" : "no selection", :status, color: :text)
        c.box(width: :grow)
        c.text format("scan %.1fms  layout %.2fms  render %.2fms  %d cmds  %.0f fps",
                      b.listing.scan_ms, st.layout_ms, st.render_ms, st.commands, st.fps), :status, color: :green
      end
    end
  end
end
