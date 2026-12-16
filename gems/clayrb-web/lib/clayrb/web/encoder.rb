# frozen_string_literal: true

require "json"

module Clayrb
  module Web
    # Turns render commands into what the JavaScript drawer (js/clayrb-web.js,
    # ClayrbCanvas#draw) reads, so a whole frame crosses from Ruby to
    # JavaScript in one call instead of one call per shape.
    #
    # A frame is a flat list of numbers, sent as little-endian Float32s
    # (base64, since JavaScript receives Ruby Strings as text), plus a JSON
    # array of the frame's strings. Each command is an opcode followed by a
    # fixed number of operands:
    #
    #   RECT    x y w h  r g b a  tl tr br bl
    #   BORDER  x y w h  r g b a  tl tr br bl  left right top bottom
    #   TEXT    x y w h  r g b a  font_id size letter_spacing string_index
    #   IMAGE   x y w h  r g b a  tl tr br bl  handle
    #   CLIP    x y w h
    #   UNCLIP
    #
    # Colors are clay's 0-255 floats; radii are listed clockwise from the
    # top left, the order canvas roundRect takes them in.
    #
    # (Packing floats is about 8x faster than JSON.generate on them, which
    # was the bulk of a frame's encoding time.)
    module Encoder
      RECT = 1
      BORDER = 2
      TEXT = 3
      IMAGE = 4
      CLIP = 5
      UNCLIP = 6

      DEFAULT_FONT_SIZE = 16

      module_function

      # Appends one command's numbers to `out` and any text to `strings`.
      # Returns false (appending nothing) for commands the drawer can't do
      # itself: custom commands, and images whose image_data has no
      # #web_image_handle.
      def encode(cmd, out, strings)
        box = cmd[:bounding_box]
        data = cmd[:render_data]
        case cmd[:command_type]
        when :rectangle
          d = data[:rectangle]
          out << RECT
          push_box(out, box)
          push_color(out, d[:background_color])
          push_radii(out, d[:corner_radius])
        when :border
          d = data[:border]
          w = d[:width]
          out << BORDER
          push_box(out, box)
          push_color(out, d[:color])
          push_radii(out, d[:corner_radius])
          out << w[:left] << w[:right] << w[:top] << w[:bottom]
        when :text
          d = data[:text]
          size = d[:font_size]
          out << TEXT
          push_box(out, box)
          push_color(out, d[:text_color])
          out << d[:font_id] << (size.zero? ? DEFAULT_FONT_SIZE : size) << d[:letter_spacing] << strings.size
          strings << utf8(d[:string_contents])
        when :image
          d = data[:image]
          image = d[:image_data]
          return false unless image.respond_to?(:web_image_handle)

          out << IMAGE
          push_box(out, box)
          push_color(out, d[:background_color])
          push_radii(out, d[:corner_radius])
          out << image.web_image_handle
        when :scissor_start
          out << CLIP
          push_box(out, box)
        when :scissor_end
          out << UNCLIP
        else
          return false
        end
        true
      end

      # Encodes a whole frame: [numbers (base64 Float32s), strings (JSON)].
      def encode_frame(commands)
        out = []
        strings = []
        commands.each { |cmd| encode(cmd, out, strings) }
        pack(out, strings)
      end

      def pack(out, strings) = [[out.pack("e*")].pack("m0"), JSON.generate(strings)]

      # Inverse of #pack, for tests: [numbers, strings].
      def unpack(numbers, strings) = [numbers.unpack1("m0").unpack("e*"), JSON.parse(strings)]

      # Text for JSON and JavaScript: valid UTF-8, invalid bytes as U+FFFD.
      def utf8(str)
        return str if str.encoding == Encoding::UTF_8 && str.valid_encoding?

        if str.encoding == Encoding::UTF_8 || str.encoding == Encoding::BINARY
          str.dup.force_encoding(Encoding::UTF_8).scrub
        else
          str.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
        end
      end

      def push_box(out, b) = out << b[:x] << b[:y] << b[:width] << b[:height]
      def push_color(out, c) = out << c[:r] << c[:g] << c[:b] << c[:a]
      def push_radii(out, r) = out << r[:top_left] << r[:top_right] << r[:bottom_right] << r[:bottom_left]
    end
  end
end
