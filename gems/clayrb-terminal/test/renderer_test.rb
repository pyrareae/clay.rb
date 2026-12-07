# frozen_string_literal: true

require "test_helper"

class RendererTest < Minitest::Test
  include TerminalTestHelpers

  def renderer(w = 12, h = 4) = Clayrb::Terminal::Renderer.new(width: w, height: h)

  def test_text_and_border
    out = renderer.to_plain([border(0, 0, 12, 4), text(1, 1, "hello")])
    assert_equal <<~TXT.chomp, out
      ┌──────────┐
      │hello     │
      │          │
      └──────────┘
    TXT
  end

  def test_rounded_and_heavy_borders
    assert_equal "╭─╮", renderer(3, 3).to_plain([border(0, 0, 3, 3, radius: 2)]).lines.first.chomp
    assert_equal "┏━┓", renderer(3, 3).to_plain([border(0, 0, 3, 3, width: 2)]).lines.first.chomp
  end

  def test_fractional_bounds_round_to_cells
    assert_equal "  ab", renderer(6, 1).to_plain([text(1.6, 0.4, "ab")])
  end

  def test_scissor_clips_drawing
    cmds = [cmd(:scissor_start, 0, 0, 3, 1), text(0, 0, "abcdef"), cmd(:scissor_end, 0, 0, 0, 0), text(0, 1, "xyz")]
    assert_equal "abc\nxyz", renderer(6, 2).to_plain(cmds)
  end

  def test_drawing_outside_canvas_is_ignored
    assert_equal "", renderer(3, 1).to_plain([text(-5, 0, "ab"), text(10, 10, "zz")])
  end

  def test_rectangle_clears_text_beneath
    assert_equal "a", renderer(3, 1).to_plain([text(0, 0, "abc"), rect(1, 0, 2, 1)])
  end

  def test_image_alt_text
    data = { image: { image_data: "pic", background_color: { r: 0, g: 0, b: 0, a: 0 }, corner_radius: NO_RADIUS } }
    assert_equal "░pic░", renderer(5, 1).to_plain([cmd(:image, 0, 0, 5, 1, data)])
  end

  def test_custom_commands_call_handler
    seen = nil
    r = Clayrb::Terminal::Renderer.new(width: 2, height: 1, on_custom: ->(c, canvas) { seen = c; canvas.put(0, 0, "*") })
    assert_equal "*", r.to_plain([cmd(:custom, 0, 0, 1, 1, custom: { custom_data: :x })])
    assert_equal :custom, seen[:command_type]
  end

  def test_ansi_output_uses_truecolor
    red = { r: 255, g: 0, b: 0, a: 255 }
    out = renderer(2, 1).to_ansi([rect(0, 0, 2, 1, red), text(0, 0, "x", WHITE)])
    assert_includes out, "\e[48;2;255;0;0m"
    assert_includes out, "\e[38;2;255;255;255m"
    assert out.end_with?("\e[0m")
  end

  def test_transparent_colors_are_skipped
    clear = { r: 9, g: 9, b: 9, a: 0 }
    assert_equal renderer.to_ansi([]), renderer.to_ansi([rect(0, 0, 12, 4, clear)])
  end

  def test_wide_characters_take_two_cells
    assert_equal "日本x", renderer(6, 1).to_plain([text(0, 0, "日本"), text(4, 0, "x")])
  end

  def test_measure_text
    r = renderer
    assert_equal [5, 1], r.measure_text("hello")
    assert_equal [4, 1], r.measure_text("日本")
    assert_equal [3, 2], r.measure_text("ab\nabc")
    assert_equal [0, 1], r.measure_text("")
  end

  # The measure contract against real clay: word wrapping in cells.
  def test_wraps_with_clay
    r = renderer(10, 3)
    ctx = Clayrb::Core::Context.new(width: 10, height: 3, measure_text: r.method(:measure_text))
    cmds = ctx.layout do |raw|
      raw.open_element
      raw.configure_open_element(layout: { sizing: { width: { type: :grow } } })
      raw.open_text_element("the quick brown fox")
      raw.close_element
    end
    assert_equal "the quick\nbrown fox\n", r.to_plain(cmds) # 3rd row empty
  end
end

class WidthTest < Minitest::Test
  W = Clayrb::Terminal::Width

  def test_widths
    assert_equal 3, W.of("abc")
    assert_equal 4, W.of("日本")
    assert_equal 1, W.of("é") # combining accent
    assert_equal 2, W.of("🙂")
  end
end
