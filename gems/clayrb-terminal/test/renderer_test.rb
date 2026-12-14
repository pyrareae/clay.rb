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

  SGR = /\e\[[0-9;]*m/

  # Every row of the ANSI output, with the renderer's own SGR codes removed,
  # must contain no control characters and occupy exactly `width` columns.
  def assert_full_rows(canvas)
    canvas.to_ansi.split("\n", -1).each_with_index do |row, y|
      plain = row.gsub(SGR, "")
      refute_match(/[\x00-\x1f\x7f\u0080-\u009f]/, plain, "control char in row #{y}: #{plain.inspect}")
      assert_equal canvas.width, Clayrb::Terminal::Width.of(plain), "row #{y} width: #{plain.inspect}"
    end
  end

  CONTROLS = ["\e", "\a", "\r", "\b", "\x00", "\x7f", "\u0085", "\u009b", "\e[2J", "\e]0;pwn\a"].freeze

  def test_control_chars_never_reach_output
    CONTROLS.each do |c|
      ["a#{c}b", "日#{c}b"].each do |str|
        r = renderer(12, 1)
        canvas = r.draw([text(0, 0, str)])
        out = canvas.to_ansi
        assert_equal out.scan(/\e/).length, out.scan(SGR).length, "raw ESC for #{str.inspect}"
        assert_full_rows(canvas)
        drawn = canvas.to_plain.rstrip
        assert_equal r.measure_text(str)[0], Clayrb::Terminal::Width.of(drawn), "measure vs draw for #{str.inspect}"
        assert_equal drawn, drawn.tr("\x00-\x1f\x7f", ""), str.inspect
      end
    end
  end

  def test_control_chars_render_as_replacement
    assert_equal "a?b", renderer(6, 1).to_plain([text(0, 0, "a\eb")])
    assert_equal [3, 1], renderer.measure_text("a\eb")
    assert_equal [3, 1], renderer.measure_text("a\u009bb")
    assert_equal "日?b", renderer(6, 1).to_plain([text(0, 0, "日\u009bb")])
  end

  def test_put_sanitizes_control_chars
    canvas = Clayrb::Terminal::Canvas.new(3, 1)
    canvas.put(0, 0, "\e")
    canvas.put(1, 0, "\u009b")
    assert_equal "??", canvas.to_plain
    assert_full_rows(canvas)
  end

  def test_tabs_expand_consistently
    r = renderer(12, 1)
    assert_equal [6, 1], r.measure_text("a\tb")
    assert_equal "a    b", r.to_plain([text(0, 0, "a\tb")])
    assert_equal "日    b", r.to_plain([text(0, 0, "日\tb")])
    assert_equal [7, 1], r.measure_text("日\tb")
  end

  def test_wide_char_at_clip_edge_becomes_space
    cmds = [cmd(:scissor_start, 0, 0, 3, 1), text(0, 0, "日本"), cmd(:scissor_end, 0, 0, 0, 0)]
    canvas = renderer(4, 1).draw(cmds)
    assert_equal "日", canvas.to_plain
    assert_equal " ", canvas[2, 0].char
    assert_full_rows(canvas)

    cmds = [cmd(:scissor_start, 1, 0, 4, 1), text(0, 0, "日本"), cmd(:scissor_end, 0, 0, 0, 0)]
    canvas = renderer(4, 1).draw(cmds)
    assert_equal "  本", canvas.to_plain
    assert_full_rows(canvas)
  end

  def test_wide_char_at_canvas_edge
    canvas = renderer(3, 1).draw([text(0, 0, "a日本")])
    assert_equal "a日", canvas.to_plain
    assert_full_rows(canvas)
  end

  def test_overwriting_half_of_wide_char_blanks_other_half
    # right half
    canvas = renderer(4, 1).draw([text(0, 0, "日本"), text(1, 0, "x")])
    assert_equal " x本", canvas.to_plain
    assert_full_rows(canvas)
    # left half
    canvas = renderer(4, 1).draw([text(0, 0, "日本"), text(2, 0, "x")])
    assert_equal "日x", canvas.to_plain
    assert_full_rows(canvas)
    # wide over the halves of two wide chars
    canvas = renderer(6, 1).draw([text(0, 0, "日本語"), text(1, 0, "中")])
    assert_equal " 中 語", canvas.to_plain
    assert_full_rows(canvas)
    # put and fill
    canvas = renderer(4, 1).draw([text(0, 0, "日本"), border(1, 0, 1, 1)])
    assert_full_rows(canvas)
    canvas = renderer(4, 1).draw([text(0, 0, "日本"), rect(1, 0, 2, 1)])
    assert_equal "", canvas.to_plain.strip
    assert_full_rows(canvas)
    canvas = Clayrb::Terminal::Canvas.new(4, 1)
    canvas.write(0, 0, "日本")
    canvas.put(3, 0, "z")
    assert_equal "日 z", canvas.to_plain
    assert_full_rows(canvas)
  end

  def test_put_wide_char_takes_two_cells
    canvas = Clayrb::Terminal::Canvas.new(3, 1)
    canvas.put(0, 0, "日")
    canvas.put(2, 0, "本") # does not fit
    assert_equal "日", canvas.to_plain
    assert_full_rows(canvas)
  end

  def test_rows_full_width_with_mixed_content
    cmds = [rect(0, 0, 10, 3), text(0, 0, "🙂日x❤️é"), text(9, 1, "日"), border(0, 0, 10, 3),
            cmd(:scissor_start, 2, 0, 5, 3), text(0, 2, "🚀🚀🚀"), cmd(:scissor_end, 0, 0, 0, 0)]
    assert_full_rows(renderer(10, 3).draw(cmds))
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

  def test_emoji_widths
    assert_equal 2, W.of("🚀") # U+1F680 transport
    assert_equal 2, W.of("🛸") # U+1F6F8
    assert_equal 2, W.of("🤖") # U+1F916
    assert_equal 2, W.of("🫠") # U+1FAE0
    assert_equal 2, W.of("⚡") # U+26A1, East Asian Wide
    assert_equal 2, W.of("✅") # U+2705
    assert_equal 2, W.of("⌛")
    assert_equal 2, W.of("❤️") # U+2764 + VS16 -> emoji presentation
    assert_equal 2, W.of("1️⃣") # keycap
    assert_equal 2, W.of("👨‍👩‍👧") # ZWJ sequence is one cluster
    assert_equal 4, W.of("👍🏽👍")
  end

  def test_text_symbols_stay_narrow
    assert_equal 1, W.of("✓") # U+2713
    assert_equal 1, W.of("★") # U+2605
    assert_equal 1, W.of("☐")
    assert_equal 1, W.of("❤") # no VS16: text presentation
    assert_equal 1, W.of("─")
  end

  def test_controls
    assert_equal 3, W.of("a\eb")
    assert_equal 3, W.of("a\u0085b")
    assert_equal 6, W.of("a\tb")
  end
end
