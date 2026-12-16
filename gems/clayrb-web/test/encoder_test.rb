# frozen_string_literal: true

require_relative "test_helper"

class EncoderTest < Minitest::Test
  include WebTestHelpers
  E = Clayrb::Web::Encoder

  # [encoded?, numbers with each string index replaced by its string]
  def encode(c)
    out = []
    strings = []
    ok = E.encode(c, out, strings)
    out[-1] = strings[out[-1]] if c[:command_type] == :text && ok
    [ok, out]
  end

  def test_rectangle_radii_clockwise_from_top_left
    radii = { top_left: 1, top_right: 2, bottom_left: 4, bottom_right: 3 }
    ok, out = encode(cmd(:rectangle, 1, 2, 3, 4, rectangle: { background_color: WHITE, corner_radius: radii }))
    assert ok
    assert_equal [E::RECT, 1, 2, 3, 4, 255, 255, 255, 255, 1, 2, 3, 4], out
  end

  def test_border_widths_follow_radii
    widths = { left: 1, right: 2, top: 3, bottom: 4, between_children: 9 }
    _, out = encode(cmd(:border, 0, 0, 10, 10, border: { color: WHITE, corner_radius: NO_RADIUS, width: widths }))
    assert_equal E::BORDER, out[0]
    assert_equal 17, out.size
    assert_equal [1, 2, 3, 4], out[-4..]
  end

  def test_text_defaults_font_size_and_keeps_string
    data = { string_contents: "héllo", text_color: WHITE, font_id: 1, font_size: 0, letter_spacing: 2, line_height: 0 }
    _, out = encode(cmd(:text, 0, 0, 50, 20, text: data))
    assert_equal [E::TEXT, 0, 0, 50, 20, 255, 255, 255, 255, 1, E::DEFAULT_FONT_SIZE, 2, "héllo"], out
  end

  def test_text_with_invalid_utf8_is_scrubbed
    bad = "ok\xFF".b
    data = { string_contents: bad, text_color: WHITE, font_id: 0, font_size: 12, letter_spacing: 0, line_height: 0 }
    _, out = encode(cmd(:text, 0, 0, 1, 1, text: data))
    assert_equal "ok�", out.last
    assert_equal Encoding::UTF_8, out.last.encoding
  end

  def test_latin1_text_is_transcoded
    assert_equal "é", E.utf8("\xE9".dup.force_encoding(Encoding::ISO_8859_1))
  end

  def test_scissor
    assert_equal [true, [E::CLIP, 1, 2, 3, 4]], encode(cmd(:scissor_start, 1, 2, 3, 4, clip: {}))
    assert_equal [true, [E::UNCLIP]], encode(cmd(:scissor_end, 0, 0, 0, 0, clip: {}))
  end

  def test_images_need_a_handle
    image = Clayrb::Web::Image.new(7, "a.png")
    data = ->(d) { { image: { background_color: WHITE, corner_radius: NO_RADIUS, image_data: d } } }
    ok, out = encode(cmd(:image, 0, 0, 5, 5, data.call(image)))
    assert ok
    assert_equal 7, out.last
    assert_equal 14, out.size
    assert_equal [false, []], encode(cmd(:image, 0, 0, 5, 5, data.call(Object.new)))
  end

  def test_custom_is_not_encoded
    assert_equal [false, []], encode(cmd(:custom, 0, 0, 1, 1, custom: {}))
  end

  def test_encode_frame_round_trips_through_float32
    data = { string_contents: "a\u0000b \"q\"", text_color: WHITE, font_id: 0, font_size: 16,
             letter_spacing: 0, line_height: 0 }
    frame = E.encode_frame([cmd(:scissor_start, 0.5, 1.25, 3, 4, clip: {}), cmd(:text, 1, 2, 3, 4, text: data),
                            cmd(:scissor_end, 0, 0, 0, 0, clip: {})])
    nums, strs = E.unpack(*frame)
    assert_equal [E::CLIP, 0.5, 1.25, 3, 4, E::TEXT, 1, 2, 3, 4, 255, 255, 255, 255, 0, 16, 0, 0, E::UNCLIP], nums
    assert_equal ["a\u0000b \"q\""], strs
  end
end
