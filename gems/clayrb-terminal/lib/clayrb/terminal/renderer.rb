# frozen_string_literal: true

module Clayrb
  module Terminal
    # Draws clay render commands into a character grid. 1 layout unit = 1 cell.
    #
    #     renderer = Clayrb::Terminal::Renderer.new(width: 80, height: 24)
    #     ui = Clayrb::UI.new(width: 80, height: 24, measure_text: renderer)
    #     puts renderer.to_ansi(ui.layout { ... })   # or #to_plain for tests
    #
    # Only depends on clayrb-core's render-command format, not on the DSL.
    class Renderer
      BORDER_CHARS = {
        square: { h: "─", v: "│", tl: "┌", tr: "┐", bl: "└", br: "┘" },
        rounded: { h: "─", v: "│", tl: "╭", tr: "╮", bl: "╰", br: "╯" },
        heavy: { h: "━", v: "┃", tl: "┏", tr: "┓", bl: "┗", br: "┛" }
      }.freeze
      IMAGE_FILL = "░"

      attr_accessor :width, :height

      # @param on_custom [#call] (command, canvas) for CUSTOM render commands
      def initialize(width:, height:, on_custom: nil)
        @width = width
        @height = height
        @on_custom = on_custom
      end

      # Text measurement for clay: display width x number of lines.
      # Font size is ignored - a terminal has exactly one.
      def measure_text(text, _config = nil)
        lines = text.split("\n", -1)
        lines = [""] if lines.empty?
        [lines.map { |l| Width.of(l) }.max, lines.length]
      end

      # @return [Canvas]
      def draw(commands)
        canvas = Canvas.new(@width, @height)
        commands.each { |cmd| draw_command(canvas, cmd) }
        canvas
      end

      def to_plain(commands) = draw(commands).to_plain
      def to_ansi(commands) = draw(commands).to_ansi

      # Writes a full frame to `io`, homing the cursor first.
      def render(commands, io: $stdout)
        io.write("\e[H", to_ansi(commands))
        io.flush
      end

      private

      def draw_command(canvas, cmd)
        x0, y0, x1, y1 = cell_rect(cmd[:bounding_box])
        data = cmd[:render_data]
        case cmd[:command_type]
        when :rectangle then draw_rectangle(canvas, x0, y0, x1, y1, data[:rectangle])
        when :border then draw_border(canvas, x0, y0, x1, y1, data[:border])
        when :text then draw_text(canvas, x0, y0, data[:text])
        when :image then draw_image(canvas, x0, y0, x1, y1, data[:image])
        when :scissor_start then canvas.push_clip(x0, y0, x1, y1)
        when :scissor_end then canvas.pop_clip
        when :custom then @on_custom&.call(cmd, canvas)
        end
      end

      def cell_rect(box)
        x0 = box[:x].round
        y0 = box[:y].round
        [x0, y0, (box[:x] + box[:width]).round, (box[:y] + box[:height]).round]
      end

      def rgb(color)
        return nil if color.nil? || color[:a].zero?

        [color[:r].round.clamp(0, 255), color[:g].round.clamp(0, 255), color[:b].round.clamp(0, 255)]
      end

      def draw_rectangle(canvas, x0, y0, x1, y1, data)
        bg = rgb(data[:background_color])
        canvas.fill(x0, y0, x1, y1, bg) if bg
      end

      def draw_border(canvas, x0, y0, x1, y1, data)
        fg = rgb(data[:color])
        w = data[:width]
        return if x1 <= x0 || y1 <= y0

        style = if [w[:left], w[:right], w[:top], w[:bottom]].max > 1 then :heavy
                elsif data[:corner_radius].values.any?(&:positive?) then :rounded
                else :square
                end
        ch = BORDER_CHARS[style]
        right = x1 - 1
        bottom = y1 - 1

        (x0..right).each do |x|
          canvas.put(x, y0, ch[:h], fg: fg) if w[:top].positive?
          canvas.put(x, bottom, ch[:h], fg: fg) if w[:bottom].positive?
        end
        (y0..bottom).each do |y|
          canvas.put(x0, y, ch[:v], fg: fg) if w[:left].positive?
          canvas.put(right, y, ch[:v], fg: fg) if w[:right].positive?
        end
        canvas.put(x0, y0, ch[:tl], fg: fg) if w[:top].positive? && w[:left].positive?
        canvas.put(right, y0, ch[:tr], fg: fg) if w[:top].positive? && w[:right].positive?
        canvas.put(x0, bottom, ch[:bl], fg: fg) if w[:bottom].positive? && w[:left].positive?
        canvas.put(right, bottom, ch[:br], fg: fg) if w[:bottom].positive? && w[:right].positive?
      end

      def draw_text(canvas, x0, y0, data)
        data[:string_contents].split("\n").each_with_index do |line, i|
          canvas.write(x0, y0 + i, line, fg: rgb(data[:text_color]))
        end
      end

      # image_data that is a String is drawn as centered alt text.
      def draw_image(canvas, x0, y0, x1, y1, data)
        tint = rgb(data[:background_color])
        (y0...y1).each { |y| (x0...x1).each { |x| canvas.put(x, y, IMAGE_FILL, fg: tint) } }
        alt = data[:image_data]
        return unless alt.is_a?(String) && y1 > y0

        label = alt[0, [x1 - x0, 0].max]
        canvas.write(x0 + ((x1 - x0 - Width.of(label)) / 2), y0 + ((y1 - y0) / 2), label, fg: tint)
      end
    end
  end
end
