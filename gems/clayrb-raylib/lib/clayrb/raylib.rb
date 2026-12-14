# frozen_string_literal: true

require "fileutils"
require "raylib"
require "clayrb/core"
require_relative "raylib/version"

module Clayrb
  # raylib renderer for clay render commands.
  module Raylib
    R = ::Raylib

    module_function

    # Loads the raylib shared library. Idempotent; call before any ::Raylib
    # function.
    #
    # By default this is the build bundled with the raylib-bindings gem (on
    # Linux that build is X11-only, so it runs through XWayland). To use your
    # own build - e.g. one with GLFW's Wayland backend for native per-monitor
    # fractional scaling - pass `lib:` or set CLAYRB_RAYLIB_LIB. A bare name
    # ("libraylib.so.550") is resolved by the system loader.
    def load!(lib: nil)
      path = library_path(lib)
      if @loaded
        return if path == @library
        raise ArgumentError, "raylib already loaded from #{@library}; can't switch to #{path} in the same process"
      end
      if path.include?(File::SEPARATOR) && !File.exist?(path)
        raise ArgumentError, "raylib library not found: #{path}"
      end

      # raylib-bindings' load_lib rescues LoadError and only warns, so check
      # that its symbols were actually attached.
      R.load_lib(path)
      raise LoadError, "failed to load raylib from #{path} (see warning above)" unless R.respond_to?(:InitWindow)

      @library = path
      @loaded = true
    end

    # Path of the loaded raylib library (nil before load!).
    def library = @library

    # Which library load! would use: explicit lib, then $CLAYRB_RAYLIB_LIB,
    # then the raylib-bindings bundle.
    def library_path(lib = nil)
      lib ||= ENV["CLAYRB_RAYLIB_LIB"]
      return File.expand_path(lib) if lib && lib.include?(File::SEPARATOR)
      return lib if lib && !lib.empty?

      bundled_library_path
    end

    def bundled_library_path
      dir = File.join(Gem::Specification.find_by_name("raylib-bindings").full_gem_path, "lib")
      arch = RUBY_PLATFORM.split("-").first
      name = case RUBY_PLATFORM
             when /mswin|msys|mingw|cygwin/ then "libraylib.dll"
             when /darwin/ then "libraylib.#{arch}.dylib"
             when /linux/ then "libraylib.#{arch}.so"
             else raise "clayrb-raylib: unsupported platform #{RUBY_PLATFORM}"
             end
      File.join(dir, name)
    end

    # A ready-made window + frame loop around a UI-like object (anything with
    # #layout, #resize, #pointer and #scroll - e.g. Clayrb::UI).
    #
    #     Clayrb::Raylib.run(title: "demo") do |window|
    #       ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
    #       window.frame(ui) { |c| ... }   # called every frame
    #     end
    #
    # width/height are logical units. With hidpi: true (default) raylib
    # opens a window of that logical size backed by a framebuffer at the
    # display's scale, and the renderer rasterizes fonts to match - so layouts
    # look the same size on any screen and stay sharp on HiDPI ones.
    #
    # Options: frames: N (stop after N frames), screenshot: "out.png" (saved
    # on the last frame, to exactly that path) - handy for smoke tests.
    # scroll_speed: pixels per mouse-wheel step. lib: see load!.
    #
    # For a loop of your own (input handling, timing, custom exit), call
    # Window#step instead of Window#frame:
    #
    #     Clayrb::Raylib.run(title: "app") do |window|
    #       ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
    #       while window.open?
    #         handle_keys
    #         stats = window.step(ui) { |c| build(c) }
    #         puts stats.layout_ms if debug?
    #       end
    #     end
    def run(width: 1024, height: 768, title: "clayrb", fps: 60, fonts: [], codepoints: nil,
            background: [24, 24, 28], frames: nil, screenshot: nil, resizable: true, hidpi: true,
            scroll_speed: 20, lib: nil)
      load!(lib: lib)
      flags = R::FLAG_MSAA_4X_HINT
      flags |= R::FLAG_WINDOW_RESIZABLE if resizable
      flags |= R::FLAG_WINDOW_HIGHDPI if hidpi
      R.SetConfigFlags(flags)
      R.InitWindow(width, height, title)
      R.SetTargetFPS(fps)
      scale = hidpi ? R.GetWindowScaleDPI().x : 1.0
      renderer = Renderer.new(fonts: fonts, codepoints: codepoints, scale: scale)
      window = Window.new(renderer, background: background, frames: frames, screenshot: screenshot,
                                    hidpi: hidpi, scroll_speed: scroll_speed)
      yield window
    ensure
      # GPU resources must go before the GL context does.
      begin
        renderer&.close
      ensure
        R.CloseWindow() if @loaded && R.IsWindowReady()
      end
    end

    # Raised by load_texture when an image can't be loaded.
    class ImageLoadError < StandardError; end

    # Formats the raylib bundled with raylib-bindings was built without.
    BUNDLED_UNSUPPORTED_FORMATS = %w[.jpg .jpeg .tga .psd].freeze

    # Loads an image file as a GPU texture (needs an open window), with
    # bilinear filtering. Pass the result as `image:` in a layout; free it with
    # `::Raylib.UnloadTexture(texture)` when done.
    # @param path [String]
    # @return [::Raylib::Texture2D]
    # @raise [ImageLoadError] if the file is missing or raylib can't decode it
    def load_texture(path)
      raise ImageLoadError, "no such file: #{path}" unless File.file?(path)

      texture = R.LoadTexture(path)
      if texture.id.zero?
        ext = File.extname(path).downcase
        hint = if BUNDLED_UNSUPPORTED_FORMATS.include?(ext) && library == bundled_library_path
                 " The raylib bundled with raylib-bindings is built without #{ext} support; build raylib " \
                   "with SUPPORT_FILEFORMAT_#{ext.delete('.').upcase.sub('JPEG', 'JPG')} and point " \
                   "CLAYRB_RAYLIB_LIB at it."
               else
                 " The file may be corrupt, or its format isn't enabled in this raylib build."
               end
        raise ImageLoadError, "could not load #{path}.#{hint}"
      end
      R.SetTextureFilter(texture, R::TEXTURE_FILTER_BILINEAR)
      texture
    end

    # Timings for one Window#step. Times are milliseconds; render_ms excludes
    # waiting for vsync / the FPS cap.
    FrameStats = Struct.new(:frame, :layout_ms, :render_ms, :commands, keyword_init: true)

    # Handle passed to the block of Raylib.run.
    class Window
      attr_reader :renderer, :frame_count
      attr_accessor :scroll_speed

      def initialize(renderer, background:, frames:, screenshot:, hidpi:, scroll_speed:)
        @renderer = renderer
        @hidpi = hidpi
        @background = R::Color.from_u8(*background, 255)
        @frames = frames
        @screenshot = screenshot
        @scroll_speed = scroll_speed
        @frame_count = 0
        @pending_screenshot = nil
      end

      # Logical size (what layouts are built in).
      def width = R.GetScreenWidth()
      def height = R.GetScreenHeight()

      # Display scale: framebuffer pixels per logical unit.
      def scale = @hidpi ? R.GetWindowScaleDPI().x : 1.0

      # False once the user closed the window (or pressed Escape).
      def open? = !R.WindowShouldClose()

      # Save the next frame drawn by #step to `path` (directories are created).
      def screenshot(path)
        @pending_screenshot = path
      end

      # Runs one frame: feeds window size, pointer and wheel input to `ui`
      # (unless input: false), builds the layout with the block, and draws it.
      # @param ui [#layout, #resize, #pointer, #scroll] e.g. a Clayrb::UI
      # @return [FrameStats]
      def step(ui, input: true, &block)
        # The scale changes when the window moves to a monitor with a
        # different scale factor (only seen per-monitor on native Wayland).
        ui.reset_measure_cache if @renderer.update_scale(scale) && ui.respond_to?(:reset_measure_cache)
        ui.resize(width, height)
        feed_input(ui) if input

        t0 = now
        commands = ui.layout(&block)
        t1 = now
        R.BeginDrawing()
        R.ClearBackground(@background)
        @renderer.render(commands)
        t2 = now
        capture(@pending_screenshot) if @pending_screenshot
        @pending_screenshot = nil
        R.EndDrawing()

        @frame_count += 1
        FrameStats.new(frame: @frame_count, layout_ms: (t1 - t0) * 1000, render_ms: (t2 - t1) * 1000,
                       commands: commands.size)
      end

      # Runs frames until the window closes (or the `frames:` limit given to
      # Raylib.run is reached), building the layout with the block each frame.
      def frame(ui, &block)
        while open?
          last = @frames && @frame_count + 1 >= @frames
          screenshot(@screenshot) if last && @screenshot
          step(ui, &block)
          break if last
        end
      end

      private

      def feed_input(ui)
        mouse = R.GetMousePosition()
        ui.pointer(mouse.x, mouse.y, down: R.IsMouseButtonDown(R::MOUSE_BUTTON_LEFT))
        wheel = R.GetMouseWheelMoveV()
        ui.scroll(wheel.x * @scroll_speed, wheel.y * @scroll_speed, dt: R.GetFrameTime())
      end

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      # raylib's TakeScreenshot drops the directory; read the framebuffer and
      # export it ourselves so the file lands exactly at `path`.
      def capture(path)
        path = File.expand_path(path)
        FileUtils.mkdir_p(File.dirname(path))
        R.rlDrawRenderBatchActive() # flush batched draws to the framebuffer first
        image = R.LoadImageFromScreen()
        begin
          raise ImageLoadError, "could not write screenshot to #{path}" unless R.ExportImage(image, path)
        ensure
          R.UnloadImage(image)
        end
      end
    end
  end
end

require_relative "raylib/renderer"
