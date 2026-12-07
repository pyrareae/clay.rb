# frozen_string_literal: true

require "clayrb"
require "clayrb/raylib"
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
    FONT_LOAD_SIZE = 32

    KEYS = {
      R::KEY_UP => :up, R::KEY_DOWN => :down, R::KEY_PAGE_UP => :page_up, R::KEY_PAGE_DOWN => :page_down,
      R::KEY_HOME => :home, R::KEY_END => :end, R::KEY_ENTER => :enter, R::KEY_KP_ENTER => :enter,
      R::KEY_BACKSPACE => :backspace, R::KEY_LEFT => :left, R::KEY_RIGHT => :right, R::KEY_F5 => :reload
    }.freeze

    # Glyphs to rasterize: ASCII, Latin-1 + Latin Extended-A (accented file
    # names), general punctuation (the ellipsis), arrows and a few shapes.
    # Clayrb::Raylib::Renderer only loads ASCII (LoadFontEx with no codepoint
    # list), so we load fonts ourselves and pass Font objects in.
    CODEPOINTS = [*32..126, *160..383, *0x2010..0x2027, *0x2190..0x2193, *0x25B2..0x25BC].freeze

    module_function

    def find_font(pattern)
      path = `fc-match -f '%{file}' '#{pattern}' 2>/dev/null`.strip
      path.empty? || !File.exist?(path) ? nil : path
    rescue Errno::ENOENT
      nil
    end

    def load_font(path, size)
      return R.GetFontDefault if path.nil?

      cps = FFI::MemoryPointer.new(:int, CODEPOINTS.size)
      cps.write_array_of_int(CODEPOINTS)
      font = R.LoadFontEx(path, size, cps, CODEPOINTS.size)
      R.SetTextureFilter(font.texture, R::TEXTURE_FILTER_BILINEAR)
      font
    end

    def clock = Process.clock_gettime(Process::CLOCK_MONOTONIC)

    def run(path, size: [1280, 800], select: nil, frames: nil, screenshot: nil, keys: nil, bench: false)
      Clayrb::Raylib.load!
      R.SetTraceLogLevel(R::LOG_WARNING)
      R.SetConfigFlags(R::FLAG_MSAA_4X_HINT | R::FLAG_WINDOW_RESIZABLE | R::FLAG_WINDOW_HIGHDPI)
      R.InitWindow(size[0], size[1], "clayrb file browser")
      R.SetWindowMinSize(760, 480)
      R.SetTargetFPS(ENV["CLAYRB_UNCAPPED"] ? 0 : 60)
      R.SetExitKey(0) # Esc shouldn't quit a file browser

      scale = R.GetWindowScaleDPI().x
      load_size = (FONT_LOAD_SIZE * scale).ceil
      fonts = [load_font(ENV["CLAYRB_FONT"] || find_font("sans"), load_size),
               load_font(find_font("monospace"), load_size)]
      renderer = Clayrb::Raylib::Renderer.new(fonts: fonts, scale: scale)
      ui = Clayrb::UI.new(width: R.GetScreenWidth(), height: R.GetScreenHeight(), measure_text: renderer)
      media = RaylibMedia.new
      app = App.new(path, ui: ui, metrics: Theme::RAYLIB, media: media)
      app.select_name(select) if select
      keys = keys&.dup || []
      samples = []
      last_frame = clock

      until R.WindowShouldClose()
        t0 = clock
        ui.resize(R.GetScreenWidth(), R.GetScreenHeight())
        input(app, ui, keys)
        t1 = clock
        commands = app.layout
        t2 = clock
        R.BeginDrawing()
        R.ClearBackground(R::Color.from_u8(17, 17, 27, 255))
        renderer.render(commands)
        t3 = clock # before EndDrawing: that's where vsync waits
        R.EndDrawing()
        now = clock
        sample = { input_ms: (t1 - t0) * 1000, layout_ms: (t2 - t1) * 1000, render_ms: (t3 - t2) * 1000,
                   frame_ms: (now - last_frame) * 1000, commands: commands.size }
        last_frame = now
        samples << sample if bench
        app.stats.record(**sample)

        next unless frames && app.stats.frames >= frames

        save_screenshot(screenshot) if screenshot
        break
      end
      report(samples, app) if bench
    ensure
      media&.close
      fonts&.each { |f| R.UnloadFont(f) unless f.texture.id == R.GetFontDefault.texture.id }
      R.CloseWindow() if R.respond_to?(:IsWindowReady) && R.IsWindowReady()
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

    # raylib's TakeScreenshot keeps only the basename and writes into the
    # working directory *at InitWindow time*, so read the pixels ourselves.
    def save_screenshot(path)
      img = R.LoadImageFromScreen()
      R.ExportImage(img, path)
      R.UnloadImage(img)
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
