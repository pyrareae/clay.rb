# frozen_string_literal: true

require_relative "model"
require_relative "theme"
require_relative "view"

module FileBrowser
  # Frame timings shown in the status bar. Smoothed so the numbers are readable.
  class Stats
    attr_reader :layout_ms, :render_ms, :input_ms, :frame_ms, :fps, :commands, :frames

    def initialize
      @layout_ms = @render_ms = @input_ms = @frame_ms = 0.0
      @fps = 0.0
      @commands = 0
      @frames = 0
    end

    def record(layout_ms:, render_ms:, input_ms: 0.0, frame_ms: nil, commands: 0)
      @frames += 1
      a = @frames < 5 ? 1.0 : 0.1
      @layout_ms += (layout_ms - @layout_ms) * a
      @render_ms += (render_ms - @render_ms) * a
      @input_ms += (input_ms - @input_ms) * a
      if frame_ms&.positive?
        @frame_ms += (frame_ms - @frame_ms) * a
        @fps = 1000.0 / @frame_ms
      end
      @commands = commands
    end
  end

  # Renderer-agnostic application: state, input handling and the layout.
  # The renderer-specific mains feed it input (pointer, keys as Symbols,
  # wheel) and draw what #layout returns.
  #
  # Media adapters provide images: #fetch(preview) -> { image:, width:, height: }
  # or { error: "..." }, plus #release(path) / #close.
  class App
    DOUBLE_CLICK_S = 0.4
    SETTLE_S = 0.08 # don't decode images while the selection is flying past
    WHEEL_ROWS = 3
    TYPEAHEAD_S = 1.0 # typed characters within this long extend the search

    attr_reader :browser, :metrics, :stats, :ui, :media, :truncator

    def initialize(path, ui:, metrics:, media:, settle: SETTLE_S,
                   clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
      @settle = settle
      @ui = ui
      @metrics = metrics
      @media = media
      @clock = clock
      @stats = Stats.new
      ui.theme = Theme.for(metrics) # palette, named styles and this renderer's sizes
      @browser = Browser.new(path, row_height: metrics.row_h, view_height: ui.height)
      @preview = nil
      @last_click = nil
      @typeahead = +""
      @typeahead_at = 0
      @drag = nil
      @selection_changed_at = now
      m = metrics
      @truncator = Truncator.new(ui.context.measure_text_callable, {
        text: { font_id: 0, font_size: m.text, letter_spacing: 0 },
        small: { font_id: 0, font_size: m.small, letter_spacing: 0 }
      })
    end

    def now = @clock.call

    # --- per-frame -------------------------------------------------------

    # Builds the frame. Returns render commands.
    def layout
      before_layout
      commands = @ui.layout { |c| render(c) }
      after_layout
      commands
    end

    # The pieces of #layout, for frame loops that call ui.layout themselves
    # (e.g. Clayrb::Raylib::Window#step).
    def before_layout = track_selection
    def render(c) = c.render(View, app: self)

    # Viewport height comes from the previous frame's layout.
    def after_layout
      box = @ui.bounds(:list_view)
      @browser.view_height = box[:height] if box && box[:height].positive?
    end

    def selected_entry = @browser.selected_entry

    # Preview of the selected entry, rebuilt when the selection changes.
    def preview
      entry = selected_entry
      return nil unless entry
      return @preview if @preview && @preview.entry.equal?(entry)

      @preview = Preview.for(entry)
    end

    # The image to draw for the current preview, or nil while settling.
    def image_for(preview)
      return nil unless preview&.image?
      return { error: preview.message } if preview.message
      return nil if now - @selection_changed_at < @settle

      @media.fetch(preview)
    end

    # Info panel rows, rebuilt only when the selected entry or its preview
    # changes (both are replaced on navigate / reload / toggle hidden).
    def info_rows
      entry = selected_entry
      prev = preview
      c = @info_cache
      return c[2] if c && c[0].equal?(entry) && c[1].equal?(prev)

      @info_cache = [entry, prev, FileInfo.rows(entry, prev).freeze]
      @info_cache[2]
    end

    # Scrollbar thumb [top, height] in layout units, or nil if everything fits.
    def thumb
      b = @browser
      return nil if b.max_scroll <= 0

      track = b.view_height
      height = [track * track / b.content_height, @metrics.row_h].max.clamp(0, track)
      [(track - height) * b.scroll_y / b.max_scroll, height]
    end

    # --- input -----------------------------------------------------------

    # Keys: :up :down :page_up :page_down :home :end :enter :backspace
    #       :parent :toggle_hidden :reload :sort_name :sort_size :sort_mtime
    def key(sym)
      b = @browser
      case sym
      when :up then b.move(-1)
      when :down then b.move(1)
      when :page_up then b.page(-1)
      when :page_down then b.page(1)
      when :home then b.home
      when :end then b.end!
      when :enter, :right then open_selected
      when :backspace, :parent, :left then go(:parent)
      when :toggle_hidden then b.toggle_hidden
      when :reload then go(:reload)
      when :sort_name then b.sort_by!(:name)
      when :sort_size then b.sort_by!(:size)
      when :sort_mtime then b.sort_by!(:mtime)
      else return false
      end
      true
    end

    # Printable characters jump to matching names (typeahead).
    def type_char(char)
      t = now
      @typeahead = +"" if t - @typeahead_at > TYPEAHEAD_S
      @typeahead_at = t
      @typeahead << char
      @browser.find_prefix(@typeahead)
    end

    # In the middle of typing a name (typeahead)?
    def typing? = !@typeahead.empty? && now - @typeahead_at <= TYPEAHEAD_S

    # Call after ui.pointer(x, y, ...) so clay's hover state is current.
    # `pressed`/`released` are edge events this frame; `down` is the level.
    def pointer(x, y, pressed: false, released: false)
      if @drag
        @drag = nil unless drag_live?
        drag_to(y) if @drag
        @drag = nil if released
        return
      end
      return unless pressed

      click(x, y)
    end

    def wheel(dy)
      return if dy.zero?

      @browser.scroll_by(-dy * @metrics.row_h * WHEEL_ROWS) if @ui.pointer_over?(:list_view)
    end

    def select_name(name)
      idx = @browser.listing.index_of(name)
      @browser.select(idx) if idx
      !idx.nil?
    end

    def go(where)
      case where
      when :parent then @browser.parent
      when :reload then @browser.reload
      else @browser.navigate(where)
      end
    end

    def open_selected
      entry = selected_entry
      return unless entry&.directory?

      @browser.open_selected
    end

    private

    def track_selection
      key = [@browser.path, selected_entry&.path]
      return if key == @last_selection_key

      @last_selection_key = key
      @selection_changed_at = now
      # New file: start the text preview at the top. Runs before the layout
      # because scroll positions can only be set outside one.
      @ui.scroll_to(:text_view, x: 0, y: 0)
    end

    def click(_x, y)
      ui = @ui
      if ui.pointer_over?(:up_button) then go(:parent)
      elsif ui.pointer_over?(:hidden_button) then @browser.toggle_hidden
      elsif ui.pointer_over?(:reload_button) then go(:reload)
      elsif (crumb = @browser.breadcrumbs.each_index.find { |i| ui.pointer_over?([:crumb, i]) })
        go(@browser.breadcrumbs[crumb][1])
      elsif (col = Listing::SORT_KEYS.find { |k| ui.pointer_over?([:header, k]) })
        @browser.sort_by!(col)
      elsif ui.pointer_over?(:thumb)
        @drag = { start_y: y, start_scroll: @browser.scroll_y, listing: @browser.listing, size: @browser.size }
      elsif ui.pointer_over?(:scrollbar)
        box = ui.bounds(:thumb)
        @browser.scroll_by(box && y < box[:y] ? -@browser.view_height : @browser.view_height)
      elsif (row = @browser.visible_range.find { |i| ui.pointer_over?([:row, i]) })
        click_row(row)
      end
    end

    def click_row(row)
      t = now
      double = @last_click && @last_click[0] == row && t - @last_click[1] < DOUBLE_CLICK_S
      @browser.select(row)
      if double
        @last_click = nil
        open_selected
      else
        @last_click = [row, t]
      end
    end

    # A drag ends when the listing it started on is replaced (navigate,
    # reload) or changes length (toggle hidden), or when everything fits.
    def drag_live?
      b = @browser
      @drag[:listing].equal?(b.listing) && @drag[:size] == b.size && !thumb.nil?
    end

    def drag_to(y)
      b = @browser
      _top, height = thumb
      free = b.view_height - height
      return if free <= 0

      target = @drag[:start_scroll] + (y - @drag[:start_y]) * b.max_scroll / free
      b.scroll_by(target - b.scroll_y)
    end
  end
end
