# frozen_string_literal: true

module Clayrb
  module Raylib
    # Draws clay render commands with raylib (via the raylib-bindings gem).
    # A Ruby port of clay's reference renderer (renderers/raylib in the clay repo).
    #
    #     Clayrb::Raylib.load!
    #     ::Raylib.InitWindow(1024, 768, "demo")
    #     renderer = Clayrb::Raylib::Renderer.new(fonts: ["/path/to/font.ttf"])
    #     ui = Clayrb::UI.new(width: 1024, height: 768, measure_text: renderer)
    #     ... BeginDrawing; renderer.render(ui.layout { ... }); EndDrawing
    #
    # Must be created after InitWindow (fonts are GPU textures).
    class Renderer
      R = ::Raylib
      MEASURE_CACHE_LIMIT = 20_000

      # Glyphs rasterized for loaded fonts unless `codepoints:` says otherwise:
      # ASCII, Latin-1 Supplement, Latin Extended-A, common punctuation
      # (dashes, quotes, ellipsis, bullets), currency, arrows, and U+FFFD.
      # raylib's own default is ASCII only, which renders "é" or "…" as "?".
      DEFAULT_CODEPOINTS = [
        *0x20..0x7E, *0xA0..0xFF, *0x100..0x17F,
        *0x2010..0x2027, *0x2030..0x203A, 0x20AC, 0x2122, *0x2190..0x2193, 0xFFFD
      ].freeze
      CORNER_SEGMENTS = 10

      attr_reader :fonts, :scale, :codepoints

      # @param fonts [Array<String, R::Font>] index = clay font_id. Strings are
      #   loaded as TTF/OTF paths (and re-rasterized when the scale changes).
      #   Defaults to raylib's built-in font.
      # @param font_load_size [Integer] rasterization size, in logical pixels
      # @param codepoints [Array<Integer, String>, Range, String, nil] glyphs to
      #   rasterize for path fonts, e.g. `"日本語"`, `0x3040..0x30FF`, or
      #   `DEFAULT_CODEPOINTS + "日本語".codepoints`. Defaults to {DEFAULT_CODEPOINTS}.
      # @param scale [Float] display scale (HiDPI); see #scale=
      # @param on_custom [#call] (command) for CUSTOM render commands
      # @param backend [Module] receiver for raylib function calls (tests pass a recorder)
      def initialize(fonts: [], font_load_size: 48, codepoints: nil, scale: 1.0, on_custom: nil, backend: ::Raylib)
        @gl = backend
        @codepoints = normalize_codepoints(codepoints || DEFAULT_CODEPOINTS)
        # Kept for the renderer's lifetime: LoadFontEx reads it on every (re)load.
        @codepoints_ptr = FFI::MemoryPointer.new(:int, @codepoints.size).write_array_of_int(@codepoints)
        @font_sources = fonts.dup.freeze
        @font_load_size = font_load_size
        @scale = scale.to_f
        @on_custom = on_custom
        @measure_cache = {}
        @clips = []
        @owned_fonts = []
        load_fonts
      end

      # Sets the display scale. Path fonts are re-rasterized at
      # font_load_size * scale so text stays crisp on HiDPI screens; layout
      # stays in logical units, so clay's output doesn't change.
      # Returns true if fonts were reloaded (callers may want to reset clay's
      # text measurement cache).
      def scale=(value)
        update_scale(value)
      end

      def update_scale(value)
        value = value.to_f
        return false unless value.positive? && (value - @scale).abs > 0.01

        @scale = value
        return false if @font_sources.none? { |f| f.is_a?(String) }

        load_fonts
        true
      end

      # Text measurement for clay. Cached because it crosses FFI and clay
      # measures word by word.
      def measure_text(text, config)
        size = config[:font_size].zero? ? 20 : config[:font_size]
        key = [text, config[:font_id], size, config[:letter_spacing]]
        @measure_cache.clear if @measure_cache.size > MEASURE_CACHE_LIMIT
        @measure_cache[key] ||= begin
          v = @gl.MeasureTextEx(font(config[:font_id]), text, size, config[:letter_spacing])
          [v.x, v.y]
        end
      end

      def render(commands)
        @clips = []
        commands.each { |cmd| draw(cmd) }
      end

      # Unloads the fonts this renderer loaded from paths. Font objects passed
      # in and raylib's default font are left alone. Call before CloseWindow
      # (Raylib.run does); safe to call more than once.
      def close
        @owned_fonts.each { |f| @gl.UnloadFont(f) }
        @owned_fonts = []
      end
      alias unload close

      private

      def font(id) = @fonts[id] || @fonts.first

      # (Re)loads every font for the current scale, then frees fonts this
      # renderer loaded previously. Font objects passed in are never unloaded.
      def load_fonts
        size = (@font_load_size * @scale).ceil
        previous = @owned_fonts
        @owned_fonts = []
        @fonts = @font_sources.map do |f|
          next f unless f.is_a?(String)

          loaded = load_font(f, size)
          @owned_fonts << loaded
          loaded
        end
        @fonts << @gl.GetFontDefault if @fonts.empty?
        previous.each { |f| @gl.UnloadFont(f) }
        @measure_cache.clear
      end

      def normalize_codepoints(spec)
        list = case spec
               when String then spec.codepoints
               when Range then spec.to_a
               when Array then spec.flat_map { |c| c.is_a?(String) ? c.codepoints : Integer(c) }
               else raise ArgumentError, "codepoints: expected a String, Range or Array, got #{spec.class}"
               end
        list = list.uniq.sort
        raise ArgumentError, "codepoints: empty" if list.empty?

        list.freeze
      end

      def load_font(path, size)
        raise ArgumentError, "font not found: #{path}" unless File.exist?(path)

        f = @gl.LoadFontEx(path, size, @codepoints_ptr, @codepoints.size)
        @gl.SetTextureFilter(f.texture, R::TEXTURE_FILTER_BILINEAR)
        f
      end

      def color(c)
        R::Color.from_u8(c[:r].round.clamp(0, 255), c[:g].round.clamp(0, 255),
                         c[:b].round.clamp(0, 255), c[:a].round.clamp(0, 255))
      end

      def draw(cmd)
        box = cmd[:bounding_box]
        data = cmd[:render_data]
        case cmd[:command_type]
        when :rectangle then draw_rectangle(box, data[:rectangle])
        when :border then draw_border(box, data[:border])
        when :text then draw_text(box, data[:text])
        when :image then draw_image(box, data[:image])
        when :scissor_start then push_clip(box)
        when :scissor_end then pop_clip
        when :custom then @on_custom&.call(cmd)
        end
      end

      # raylib's scissor mode doesn't nest: EndScissorMode turns clipping off
      # entirely. Keep a stack of clip rects (each intersected with the one
      # outside it) so ending an inner clip restores the outer one.
      def push_clip(box)
        x0 = box[:x]
        y0 = box[:y]
        x1 = x0 + box[:width]
        y1 = y0 + box[:height]
        if (outer = @clips.last)
          x0 = [x0, outer[0]].max
          y0 = [y0, outer[1]].max
          x1 = [x1, outer[2]].min
          y1 = [y1, outer[3]].min
        end
        clip = [x0, y0, [x1, x0].max, [y1, y0].max]
        @clips << clip
        apply_clip(clip)
      end

      def pop_clip
        @clips.pop
        if @clips.empty?
          @gl.EndScissorMode()
        else
          apply_clip(@clips.last)
        end
      end

      def apply_clip((x0, y0, x1, y1))
        @gl.BeginScissorMode(x0.round, y0.round, (x1 - x0).round, (y1 - y0).round)
      end

      def draw_rectangle(box, data)
        c = color(data[:background_color])
        radius = data[:corner_radius][:top_left]
        if radius.positive?
          rect = R::Rectangle.create(box[:x], box[:y], box[:width], box[:height])
          roundness = (radius * 2.0) / [box[:width], box[:height]].min
          @gl.DrawRectangleRounded(rect, roundness, CORNER_SEGMENTS, c)
        else
          @gl.DrawRectangle(box[:x].round, box[:y].round, box[:width].round, box[:height].round, c)
        end
      end

      def draw_border(box, data)
        x = box[:x]
        y = box[:y]
        w = box[:width]
        h = box[:height]
        bw = data[:width]
        r = data[:corner_radius]
        c = color(data[:color])

        rect = lambda do |rx, ry, rw, rh|
          @gl.DrawRectangle(rx.round, ry.round, rw.round, rh.round, c) if rw.positive? && rh.positive?
        end
        rect.call(x, y + r[:top_left], bw[:left], h - r[:top_left] - r[:bottom_left]) if bw[:left].positive?
        rect.call(x + w - bw[:right], y + r[:top_right], bw[:right], h - r[:top_right] - r[:bottom_right]) if bw[:right].positive?
        rect.call(x + r[:top_left], y, w - r[:top_left] - r[:top_right], bw[:top]) if bw[:top].positive?
        rect.call(x + r[:bottom_left], y + h - bw[:bottom], w - r[:bottom_left] - r[:bottom_right], bw[:bottom]) if bw[:bottom].positive?

        ring = lambda do |cx, cy, radius, width, start|
          next unless radius.positive? && width.positive?

          @gl.DrawRing(R::Vector2.create(cx, cy), radius - width, radius, start, start + 90, CORNER_SEGMENTS, c)
        end
        ring.call(x + r[:top_left], y + r[:top_left], r[:top_left], bw[:top], 180)
        ring.call(x + w - r[:top_right], y + r[:top_right], r[:top_right], bw[:top], 270)
        ring.call(x + r[:bottom_left], y + h - r[:bottom_left], r[:bottom_left], bw[:bottom], 90)
        ring.call(x + w - r[:bottom_right], y + h - r[:bottom_right], r[:bottom_right], bw[:bottom], 0)
      end

      def draw_text(box, data)
        size = data[:font_size].zero? ? 20 : data[:font_size]
        c = data[:text_color]
        c = { r: 0, g: 0, b: 0, a: 255 } if c[:a].zero? # unset color -> black
        @gl.DrawTextEx(font(data[:font_id]), data[:string_contents], R::Vector2.create(box[:x], box[:y]),
                     size, data[:letter_spacing], color(c))
      end

      # image_data must be a Raylib::Texture2D (e.g. from LoadTexture).
      def draw_image(box, data)
        tex = data[:image_data]
        return unless tex.is_a?(R::Texture)

        tint = data[:background_color][:a].zero? ? R::WHITE : color(data[:background_color])
        src = R::Rectangle.create(0, 0, tex.width, tex.height)
        dst = R::Rectangle.create(box[:x], box[:y], box[:width], box[:height])
        @gl.DrawTexturePro(tex, src, dst, R::Vector2.create(0, 0), 0, tint)
      end
    end
  end
end
