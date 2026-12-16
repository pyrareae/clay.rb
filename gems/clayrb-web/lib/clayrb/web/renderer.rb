# frozen_string_literal: true

module Clayrb
  module Web
    # An image for `image:` elements, made by Renderer#load_image. Draws
    # nothing until the browser has decoded it.
    class Image
      attr_reader :web_image_handle, :source

      def initialize(handle, source)
        @web_image_handle = handle
        @source = source
      end

      def inspect = "#<#{self.class} #{@web_image_handle} #{@source.is_a?(String) ? @source : '(object)'}>"
    end

    # Draws clay render commands on an HTML canvas, through the JavaScript
    # drawer in js/clayrb-web.js (ClayrbCanvas), and measures text with the
    # browser's fonts.
    #
    # Layout units are CSS pixels; the drawer scales to the display's
    # devicePixelRatio, so layouts look the same size on every screen.
    #
    #     renderer = Clayrb::Web::Renderer.new(drawer)   # drawer: see Window
    #     ui = Clayrb::UI.new(width: w, height: h, measure_text: renderer)
    #     renderer.render(ui.layout { |c| ... })
    #
    # The drawer is anything with the methods below; Window passes a
    # JsDrawer around a ClayrbCanvas, tests pass a Ruby double.
    #
    #   measure(text, font_id, size, letter_spacing) -> width (Numeric)
    #   draw(numbers, strings, clear) -- see Encoder for the format
    #   register_image(source) -> Integer handle
    #   context -> the canvas's CanvasRenderingContext2D (for custom commands)
    class Renderer
      MEASURE_CACHE_LIMIT = 20_000

      attr_reader :drawer, :line_height

      # @param drawer see above
      # @param line_height [Float] text line height, as a multiple of the
      #   font size (used unless the text config sets line_height)
      # @param on_custom [#call] (command, context) for CUSTOM render
      #   commands, drawn in order with the rest of the frame
      def initialize(drawer, line_height: 1.25, on_custom: nil)
        @drawer = drawer
        @line_height = line_height.to_f
        @on_custom = on_custom
        @measure_cache = {}
      end

      # Text measurement for clay. Cached: each miss is a call into
      # JavaScript, and clay measures word by word.
      def measure_text(text, config)
        size = config[:font_size]
        size = Encoder::DEFAULT_FONT_SIZE if size.zero?
        spacing = config[:letter_spacing]
        lh = config[:line_height]
        key = [text, config[:font_id], size, spacing]
        @measure_cache.clear if @measure_cache.size > MEASURE_CACHE_LIMIT
        width = @measure_cache[key] ||= @drawer.measure(Encoder.utf8(text), config[:font_id], size, spacing).to_f
        [width, lh.positive? ? lh : (size * @line_height).round]
      end

      # Forget cached measurements, e.g. once a web font has loaded (then
      # also call reset_measure_cache on the UI, which caches words too).
      def reset_measure_cache
        @measure_cache.clear
      end

      # Clears the canvas and draws the commands.
      def render(commands)
        out = []
        strings = []
        clear = true
        commands.each do |cmd|
          next if Encoder.encode(cmd, out, strings)
          next unless cmd[:command_type] == :custom && @on_custom

          @drawer.draw(*Encoder.pack(out, strings), clear)
          out = []
          strings = []
          clear = false
          @on_custom.call(cmd, @drawer.context)
        end
        @drawer.draw(*Encoder.pack(out, strings), clear)
      end

      # An image for `image:` elements.
      # @param source [String, Object] a URL, or (in the browser) any
      #   JS::Object drawImage accepts: an HTMLImageElement, ImageBitmap,
      #   canvas, video...
      # @return [Image]
      def load_image(source)
        Image.new(@drawer.register_image(source).to_i, source)
      end
    end
  end
end
