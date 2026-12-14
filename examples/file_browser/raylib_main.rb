# frozen_string_literal: true

require "clayrb"
require "clayrb/raylib"
require "open3"
require_relative "app"

module FileBrowser
  # Loads images as GPU textures with a small LRU cache. Textures are unloaded
  # on eviction and on #close; clay only ever sees the Texture2D struct.
  class RaylibMedia
    R = ::Raylib
    MAX_TEXTURE = 4096 # downscale huge images before upload

    def initialize(capacity: 8)
      @capacity = capacity
      @cache = {} # insertion-ordered: oldest first
    end

    def fetch(preview)
      e = preview.entry
      key = [e.path, e.mtime.to_f, e.size]
      if (hit = @cache.delete(key))
        @cache[key] = hit # mark most recently used
        return hit
      end
      item = load(e.path)
      @cache[key] = item
      evict
      item
    end

    def size = @cache.size

    def close
      @cache.each_value { |v| R.UnloadTexture(v[:image]) if v[:image] }
      @cache.clear
    end

    private

    def evict
      while @cache.size > @capacity
        _key, item = @cache.shift
        R.UnloadTexture(item[:image]) if item[:image]
      end
    end

    def load(path)
      img = R.LoadImage(path)
      return { error: "Could not decode image" } if img.data.null? || img.width <= 0

      w = img.width
      h = img.height
      if w > MAX_TEXTURE || h > MAX_TEXTURE
        f = MAX_TEXTURE.to_f / [w, h].max
        R.ImageResize(img, (w * f).round.clamp(1, MAX_TEXTURE), (h * f).round.clamp(1, MAX_TEXTURE))
      end
      tex = R.LoadTextureFromImage(img)
      R.UnloadImage(img)
      return { error: "Could not upload texture" } unless R.IsTextureValid(tex)

      R.GenTextureMipmaps(tex)
      R.SetTextureFilter(tex, R::TEXTURE_FILTER_TRILINEAR)
      { image: tex, width: w, height: h }
    end
  end

  module RaylibMain
    R = ::Raylib

    KEYS = {
      R::KEY_UP => :up, R::KEY_DOWN => :down, R::KEY_PAGE_UP => :page_up, R::KEY_PAGE_DOWN => :page_down,
      R::KEY_HOME => :home, R::KEY_END => :end, R::KEY_ENTER => :enter, R::KEY_KP_ENTER => :enter,
      R::KEY_BACKSPACE => :backspace, R::KEY_LEFT => :left, R::KEY_RIGHT => :right, R::KEY_F5 => :reload
    }.freeze

    # The renderer's default glyphs (Latin, punctuation incl. the ellipsis,
    # arrows) plus the triangles used as sort markers.
    CODEPOINTS = Clayrb::Raylib::Renderer::DEFAULT_CODEPOINTS + [*0x25B2..0x25BC]

    module_function

    def find_font(pattern)
      out, _status = Open3.capture2("fc-match", "-f", "%{file}", pattern, err: File::NULL)
      path = out.strip
      path.empty? || !File.exist?(path) ? nil : path
    rescue Errno::ENOENT
      nil
    end

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    def run(path, size: [1280, 800], select: nil, frames: nil, screenshot: nil, keys: nil, bench: false)
      Clayrb::Raylib.load!
      R.SetTraceLogLevel(R::LOG_WARNING)
      fonts = [ENV["CLAYRB_FONT"] || find_font("sans"), find_font("monospace")].compact
      Clayrb::Raylib.run(width: size[0], height: size[1], title: "clayrb file browser", fonts: fonts,
                         codepoints: CODEPOINTS, fps: ENV["CLAYRB_UNCAPPED"] ? 0 : 60,
                         background: [17, 17, 27]) do |window|
        R.SetWindowMinSize(760, 480)
        R.SetExitKey(0) # Esc shouldn't quit a file browser
        ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
        media = RaylibMedia.new
        begin
          app = App.new(path, ui: ui, metrics: Theme::RAYLIB, media: media)
          app.select_name(select) if select
          loop_frames(window, app, ui, keys: keys&.dup || [], frames: frames, screenshot: screenshot, bench: bench)
        ensure
          media.close # textures need the GL context, which Raylib.run closes after this block
        end
      end
    end

    # Our own loop around Window#step: app-level input (keys, clicks, the
    # virtualized list's wheel) runs before the frame, with clay's pointer
    # state fed first so hover/click tests see this frame's mouse position.
    def loop_frames(window, app, ui, keys:, frames:, screenshot:, bench:)
      samples = []
      last_frame = clock
      while window.open?
        t0 = clock
        input(app, ui, keys)
        input_ms = (clock - t0) * 1000
        last = frames && app.stats.frames + 1 >= frames
        window.screenshot(screenshot) if last && screenshot

        app.before_layout
        frame = window.step(ui, input: false) { |c| app.render(c) }
        app.after_layout

        now = clock
        sample = { input_ms: input_ms, layout_ms: frame.layout_ms, render_ms: frame.render_ms,
                   frame_ms: (now - last_frame) * 1000, commands: frame.commands }
        last_frame = now
        samples << sample if bench
        app.stats.record(**sample)
        break if last
      end
      report(samples, app) if bench
    end

    def input(app, ui, scripted)
      mouse = R.GetMousePosition()
      ui.pointer(mouse.x, mouse.y, down: R.IsMouseButtonDown(R::MOUSE_BUTTON_LEFT))
      wheel = R.GetMouseWheelMoveV()
      ui.scroll(wheel.x * 40, wheel.y * 40, dt: R.GetFrameTime()) # clay scroll containers (text preview)
      app.wheel(wheel.y)                                            # our virtualized list
      app.pointer(mouse.x, mouse.y, pressed: R.IsMouseButtonPressed(R::MOUSE_BUTTON_LEFT),
                                    released: R.IsMouseButtonReleased(R::MOUSE_BUTTON_LEFT))

      if (k = scripted.shift)
        k.to_s.start_with?("type:") ? k.to_s.delete_prefix("type:").each_char { app.type_char(_1) } : app.key(k)
      end
      ctrl = R.IsKeyDown(R::KEY_LEFT_CONTROL) || R.IsKeyDown(R::KEY_RIGHT_CONTROL)
      alt = R.IsKeyDown(R::KEY_LEFT_ALT) || R.IsKeyDown(R::KEY_RIGHT_ALT)
      KEYS.each do |key, sym|
        next unless R.IsKeyPressed(key) || R.IsKeyPressedRepeat(key)

        app.key(alt && sym == :up ? :parent : sym)
      end
      app.key(:toggle_hidden) if ctrl && R.IsKeyPressed(R::KEY_H)
      while (cp = R.GetCharPressed()).positive?
        app.type_char([cp].pack("U")) unless ctrl || alt
      end
    end

    def report(samples, app)
      s = samples.drop(5)
      return if s.empty?

      avg = ->(k) { s.sum { _1[k] } / s.size }
      p95 = ->(k) { s.map { _1[k] }.sort[(s.size * 0.95).floor.clamp(0, s.size - 1)] }
      puts format("%s (%d entries, %d frames)", app.browser.path, app.browser.size, s.size)
      %i[input_ms layout_ms render_ms frame_ms].each do |k|
        puts format("  %-10s avg %7.2f  p95 %7.2f", k, avg[k], p95[k])
      end
      puts format("  commands   avg %7.0f   fps %.1f", avg[:commands], 1000 / avg[:frame_ms])
    end
  end
end
