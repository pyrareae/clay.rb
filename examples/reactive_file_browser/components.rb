# frozen_string_literal: true

require "clayrb/reactive"
require_relative "../file_browser/theme"
require_relative "../file_browser/view" # Styles and Truncator (its components aren't used here)
require_relative "state"

# examples/file_browser, rebuilt on clayrb-reactive. Same model, theme and
# look; what changed:
#
# - no App#click chain: handlers sit on the elements (on_press, on_click with
#   double-click counts, on_drag for the scrollbar thumb, on_wheel)
# - no hand-rolled caches: the preview and info rows are computeds
# - the image "settle" delay is a watcher plus a timer instead of timestamps
# - frames are only drawn when something changed (see "frames" in the
#   status bar)
module ReactiveFileBrowser
  WHEEL_ROWS = 3       # rows per wheel notch
  SETTLE_S = 0.08      # don't decode images while the selection is flying past
  TYPEAHEAD_S = 1.0    # typed prefix resets after this pause

  # An App that remembers how long its last frame took.
  class TimedApp < Clayrb::Reactive::App
    attr_reader :frame_ms

    def frame
      t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      super
    ensure
      @frame_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t) * 1000
    end
  end

  # Shared setup: everything below the root injects the same things.
  class Part < Clayrb::Reactive::Component
    include FileBrowser::Theme

    def setup
      @state = inject(:state)
      @m = inject(:metrics)
      @s = FileBrowser::Styles.for(@m)
      @truncator = inject(:truncator)
    end
  end

  class Root < Clayrb::Reactive::Component
    include FileBrowser::Theme

    prop :path, :metrics, :media
    prop :initial_selection # a file name in `path`
    prop :settle, default: SETTLE_S

    def setup
      m = metrics
      @state = State.new(path, row_height: m.row_h, view_height: app.height)
      if (name = initial_selection)
        @state.change { |b| (i = b.listing.index_of(name)) && b.select(i) }
      end
      provide(:state, @state)
      provide(:metrics, m)
      provide(:media, media)
      provide(:truncator, FileBrowser::Truncator.new(app.ui.context.measure_text_callable, {
                                                       text: { font_id: 0, font_size: m.text, letter_spacing: 0 },
                                                       small: { font_id: 0, font_size: m.small, letter_spacing: 0 }
                                                     }))

      # A new selection: scroll the text preview back up, and hold image
      # decoding until the selection stays put for `settle` seconds.
      settled = signal(true)
      provide(:settled, settled)
      watch(@state.selected_entry_computed) do
        app.ui.scroll_to(:text_view, x: 0, y: 0)
        unless settle.zero?
          settled.value = false
          timer = after(settle) { settled.value = true }
          on_cleanup { timer.cancel } # selection moved on first
        end
      end

      @typeahead = +""
      @typeahead_timer = nil
      app.on_key { |e| key(e) }
    end

    def render(c)
      m = metrics
      s = FileBrowser::Styles.for(m)
      c.box(:root, s.root) do
        c.render Toolbar
        c.box(:body, width: :grow, height: :grow, direction: :row, gap: m.u, padding: [0, m.u]) do
          c.render FileList
          side_w = [(app.width * m.side_ratio).floor, m.side_min].max
          c.box(:side, width: c.grow(min: m.side_min, max: side_w), height: :grow, direction: :column, gap: m.u) do
            c.render PreviewPane
            c.render InfoPanel
          end
        end
        c.render StatusBar
      end
    end

    private

    def key(e)
      # "." toggles hidden files (as in nnn: a terminal can't send Ctrl+H)
      # unless it continues a typed name, so typing "foo.txt" still works.
      return @state.change(&:toggle_hidden) if e.char == "." && @typeahead.empty?
      return typeahead(e.char) if e.char

      case [e.key, e.mods]
      in [:up, [:alt]] then @state.change(&:parent)
      in [:up, _] then @state.change { _1.move(-1) }
      in [:down, _] then @state.change { _1.move(1) }
      in [:page_up, _] then @state.change { _1.page(-1) }
      in [:page_down, _] then @state.change { _1.page(1) }
      in [:home, _] then @state.change(&:home)
      in [:end, _] then @state.change(&:end!)
      in [:enter | :right, _] then @state.change(&:open_selected)
      in [:backspace | :left, _] then @state.change(&:parent)
      in [:h, [:ctrl]] then @state.change(&:toggle_hidden)
      in [:f5, _] then @state.change(&:reload)
      else return
      end
      e.stop!
    end

    # Printable characters jump to matching names.
    def typeahead(char)
      @typeahead_timer&.cancel
      @typeahead_timer = after(TYPEAHEAD_S) { @typeahead = +"" }
      prefix = (@typeahead << char).dup
      @state.change { _1.find_prefix(prefix) }
    end
  end

  class Toolbar < Part
    def render(c)
      m = @m
      s = @s
      state = @state
      c.box(:toolbar, width: :grow, direction: :row, padding: [m.u / 2, m.u], gap: m.u, align_y: :center) do
        button(c, :up_button, "Up") { state.change(&:parent) }
        button(c, :reload_button, "Reload") { state.change(&:reload) }
        c.box(:crumbs, width: :grow, direction: :row, align_y: :center, bg: MANTLE, radius: m.radius,
                       padding: [m.u / 4, m.u / 2], clip: :horizontal) do
          crumbs = state.breadcrumbs
          crumbs.each_with_index do |(label, path), i|
            last = i == crumbs.size - 1
            c.box([:crumb, i], s.crumb, bg: last ? SURFACE0 : MANTLE, hover: { bg: SURFACE1 },
                                        on_click: -> { state.change { _1.navigate(path) } }) do
              c.text label, s.text, color: last ? BLUE : TEXT
            end
            c.text "/", s.dim unless i.zero? || last
          end
        end
        hidden = state.browser.show_hidden? ? "Hidden: on" : "Hidden: off"
        button(c, :hidden_button, hidden) { state.change(&:toggle_hidden) }
      end
    end

    private

    def button(c, id, label, &on_click)
      c.box(id, @s.button, hover: @s.button_active, on_click: on_click) { c.text label, @s.text }
    end
  end

  class FileList < Part
    HEADERS = [[:name, "Name"], [:size, "Size"], [:mtime, "Modified"]].freeze
    HOVER_ROW = { bg: HOVER }.freeze

    def setup
      super
      @notch = inject(:wheel_notch) # wheel distance per notch, from the host
    end

    def render(c)
      m = @m
      # Borders are drawn inside the box, so keep 1 unit of padding for them.
      c.box(:list_panel, @s.panel, width: c.grow(min: m.list_min), height: :grow, padding: 1, gap: 0) do
        header(c)
        c.box(:list_area, width: :grow, height: :grow, direction: :row) do
          rows(c)
          scrollbar(c)
        end
      end
    end

    private

    def header(c)
      m = @m
      listing = @state.browser.listing
      c.box(:list_header, @s.row, height: m.row_h, bg: BASE) do
        c.box(width: m.icon_w)
        HEADERS.each do |key, label|
          width = { name: :grow, size: m.size_w, mtime: m.date_w }[key]
          arrow = if listing.sort == key then listing.reverse ? " v" : " ^" else "" end
          c.box([:header, key], @s.header_cell, width: width, align_x: key == :size ? :right : :left,
                                                on_click: -> { @state.change { _1.sort_by!(key) } }) do
            c.text "#{label}#{arrow}", @s.muted, color: c.hovered? || listing.sort == key ? BLUE : SUBTEXT
          end
        end
        c.box(width: m.scrollbar_w)
      end
    end

    # Virtualized: only rows intersecting the viewport are declared. The
    # viewport height comes from the last frame's layout; c.bounds is
    # tracked, so a resize draws one more frame with the new row range.
    def rows(c)
      m = @m
      height = c.bounds(:list_view)&.dig(:height)
      @state.view_height = height if height&.positive?
      b = @state.browser
      range = b.visible_range
      offset = (range.first * m.row_h) - b.scroll_y
      name_w = c.bounds([:header, :name])&.dig(:width) || (m.list_min / 2)
      c.box(:list_view, width: :grow, height: :grow, direction: :column,
                        clip: { vertical: true, horizontal: true, child_offset: [0, offset] },
                        on_wheel: lambda { |e|
                          @state.change { _1.scroll_by(-e.dy * m.row_h * WHEEL_ROWS / @notch) }
                          e.stop!
                        }) do
        if b.listing.error
          message(c, "Cannot read directory: #{b.listing.error}", @s.error)
        elsif b.size.zero?
          message(c, b.listing.show_hidden? ? "(empty directory)" : "(no visible entries - try Hidden: on)", @s.muted)
        end
        range.each { |i| row(c, b, i, name_w) }
      end
    end

    def row(c, b, i, name_w)
      m = @m
      s = @s
      entry = b.entries[i]
      selected = i == b.selected
      bg = if selected then SELECTED
           elsif i.odd? then ZEBRA
           else BASE
           end
      label, color = FileBrowser::Theme.icon(entry)
      name_color = if entry.directory? then BLUE
                   elsif entry.broken_link? then RED
                   elsif entry.hidden? then OVERLAY
                   else TEXT
                   end
      name = @truncator.fit(entry.display_name, name_w, :text)
      c.box([:row, i], s.row, bg: bg, hover: selected ? nil : HOVER_ROW,
                              on_press: -> { @state.change { _1.select(i) } },
                              on_click: ->(e) { @state.change(&:open_selected) if e.clicks == 2 }) do
        c.box(width: m.icon_w, align_x: :center) { c.text label, s.badge, color: color }
        c.box(width: :grow) { c.text name, s.text, color: name_color, wrap: :none }
        c.box(width: m.size_w, align_x: :right) { c.text entry.size_label, s.muted, wrap: :none }
        c.box(width: m.date_w) { c.text entry.mtime_label, s.dim, wrap: :none }
      end
    end

    def message(c, text, style)
      c.box(width: :grow, padding: @m.u) { c.text text, style }
    end

    # Click the track to page; drag the thumb.
    def scrollbar(c)
      m = @m
      thumb = @state.thumb(m.row_h)
      c.box(:scrollbar, width: m.scrollbar_w, height: :grow, direction: :column, bg: MANTLE,
                        on_press: ->(e) { page_toward(e.y) }) do
        next unless thumb

        top, height = thumb
        c.box(width: :grow, height: top) if top.positive?
        c.box(:thumb, width: :grow, height: height, bg: SURFACE2, radius: m.scrollbar_w / 2, hover: { bg: OVERLAY },
                      on_press: :stop!.to_proc, on_drag: method(:drag_thumb))
      end
    end

    def page_toward(y)
      thumb = app.ui.bounds(:thumb)
      @state.change { |b| b.scroll_by(thumb && y < thumb[:y] ? -b.view_height : b.view_height) }
    end

    # dy is the distance from where the drag started. The drag ends early if
    # the listing it started on is replaced or changes length.
    def drag_thumb(e)
      b = @state.browser
      case e.phase
      when :start then @drag = { scroll: b.scroll_y, listing: b.listing, size: b.size }
      when :end then @drag = nil
      when :move
        return unless @drag
        return @drag = nil unless @drag[:listing].equal?(b.listing) && @drag[:size] == b.size

        _top, height = @state.thumb(@m.row_h) || (return @drag = nil)
        free = b.view_height - height
        return if free <= 0

        target = @drag[:scroll] + (e.dy * b.max_scroll / free)
        @state.change { _1.scroll_by(target - _1.scroll_y) }
      end
    end
  end

  class PreviewPane < Part
    def setup
      super
      @media = inject(:media)
      @settled = inject(:settled)
    end

    def render(c)
      m = @m
      s = @s
      preview = @state.preview
      c.box(:preview, s.panel, width: :grow, height: :grow) do
        c.box(width: :grow, direction: :row, gap: m.u) do
          c.text "Preview", s.title
          c.text kind_label(preview), s.dim if preview
        end
        case preview&.kind
        when nil then centered(c, "Nothing selected", s.muted)
        when :image then image(c, preview)
        when :text then text(c, preview)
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

    def image(c, preview)
      return centered(c, preview.message, @s.error) if preview.message
      return centered(c, "Loading...", @s.muted) unless @settled.value

      img = @media.fetch(preview)
      return centered(c, img[:error], @s.error) if img[:error]

      w = img[:width].to_f
      h = img[:height].to_f / @m.cell_aspect
      c.box(:image_area, width: :grow, height: :grow, align: :center, bg: MANTLE, radius: @m.radius) do
        c.box(:image, width: c.grow(max: w), height: c.grow(max: h), aspect_ratio: w / h, image: img[:image])
      end
    end

    def text(c, preview)
      m = @m
      lines = preview.lines
      c.box(:text_view, width: :grow, height: :grow, direction: :row, gap: m.u,
                        bg: MANTLE, radius: m.radius, padding: m.u / 2, scroll: true) do
        c.box(direction: :column, width: m.line_no_w, align_x: :right) do
          lines.each_index { |i| c.text (i + 1).to_s, @s.mono_muted }
        end
        c.box(direction: :column) do
          # clay gives "" zero height: blank lines use a no-break space.
          lines.each { |line| c.text line.strip.empty? ? " " : line, @s.mono }
        end
      end
    end
  end

  class InfoPanel < Part
    def render(c)
      m = @m
      s = @s
      c.box(:info, s.panel, width: :grow) do
        c.text "Info", s.title
        rows = @state.info_rows
        c.text "Nothing selected", s.muted if rows.empty?
        panel_w = c.bounds(:info)&.dig(:width) || m.side_min
        value_w = panel_w - (3 * m.u) - m.label_w - 2
        rows.each_with_index do |(label, value), i|
          c.box([:info_row, i], width: :grow, direction: :row, gap: m.u) do
            c.box(width: m.label_w) { c.text label, s.dim }
            mode = label == "Path" || label == "Link" ? :middle : :end
            c.box(width: :grow) do
              c.text @truncator.fit(value, value_w, :small, mode: mode), s.muted,
                     color: label == "Error" ? RED : TEXT, wrap: :none
            end
          end
        end
      end
    end
  end

  class StatusBar < Part
    def render(c)
      m = @m
      s = @s
      b = @state.browser
      c.box(:status, width: :grow, direction: :row, padding: [m.u / 2, m.u], gap: m.u * 2, bg: MANTLE) do
        dirs = b.listing.directory_count
        c.text "#{b.size} items (#{dirs} dirs, #{b.size - dirs} files)", s.status
        sel = @state.selected_entry
        name = sel && @truncator.fit(sel.display_name, app.width / 4, :small)
        c.text(sel ? "#{b.selected + 1}/#{b.size}  #{name}" : "no selection", s.status, color: TEXT)
        c.box(width: :grow)
        # Untracked: these change every frame and would otherwise cause one.
        c.text format("scan %.1fms  last frame %.2fms  %d frames", b.listing.scan_ms, app.frame_ms.to_f, app.frames),
               s.status, color: GREEN
      end
    end
  end
end
