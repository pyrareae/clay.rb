# frozen_string_literal: true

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
    #   Clayrb::Raylib.run(title: "demo") do |window|
    #     ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
    #     window.frame(ui) { |c| ... }   # called every frame
    #   end
    #
    # width/height are logical units. With hidpi: true (default) raylib
    # opens a window of that logical size backed by a framebuffer at the
    # display's scale, and the renderer rasterizes fonts to match - so layouts
    # look the same size on any screen and stay sharp on HiDPI ones.
    #
    # Options: frames: N (stop after N frames), screenshot: "out.png" (saved
    # on the last frame) - handy for smoke tests. lib: see load!.
    def run(width: 1024, height: 768, title: "clayrb", fps: 60, fonts: [], background: [24, 24, 28],
            frames: nil, screenshot: nil, resizable: true, hidpi: true, lib: nil)
      load!(lib: lib)
      flags = R::FLAG_MSAA_4X_HINT
      flags |= R::FLAG_WINDOW_RESIZABLE if resizable
      flags |= R::FLAG_WINDOW_HIGHDPI if hidpi
      R.SetConfigFlags(flags)
      R.InitWindow(width, height, title)
      R.SetTargetFPS(fps)
      scale = hidpi ? R.GetWindowScaleDPI().x : 1.0
      window = Window.new(Renderer.new(fonts: fonts, scale: scale), background, frames, screenshot, hidpi)
      yield window
    ensure
      R.CloseWindow() if @loaded && R.IsWindowReady()
    end

    # Handle passed to the block of Raylib.run.
    class Window
      attr_reader :renderer, :frame_count

      def initialize(renderer, background, frames, screenshot, hidpi)
        @renderer = renderer
        @hidpi = hidpi
        @background = R::Color.from_u8(*background, 255)
        @frames = frames
        @screenshot = screenshot
        @frame_count = 0
      end

      # Logical size (what layouts are built in).
      def width = R.GetScreenWidth()
      def height = R.GetScreenHeight()

      # Display scale: framebuffer pixels per logical unit.
      def scale = @hidpi ? R.GetWindowScaleDPI().x : 1.0

      # Runs the frame loop until the window closes, building the layout with
      # the given block each frame.
      def frame(ui, &block)
        until R.WindowShouldClose()
          # The scale changes when the window moves to a monitor with a
          # different scale factor (only seen per-monitor on native Wayland).
          if @renderer.update_scale(scale) && ui.respond_to?(:reset_measure_cache)
            ui.reset_measure_cache
          end
          ui.resize(width, height)
          mouse = R.GetMousePosition()
          ui.pointer(mouse.x, mouse.y, down: R.IsMouseButtonDown(R::MOUSE_BUTTON_LEFT))
          wheel = R.GetMouseWheelMoveV()
          ui.scroll(wheel.x * 20, wheel.y * 20, dt: R.GetFrameTime())

          commands = ui.layout(&block)
          R.BeginDrawing()
          R.ClearBackground(@background)
          @renderer.render(commands)
          R.EndDrawing()

          @frame_count += 1
          next unless @frames && @frame_count >= @frames

          R.TakeScreenshot(@screenshot) if @screenshot
          break
        end
      end
    end
  end
end

require_relative "raylib/renderer"
