# frozen_string_literal: true

require "test_helper"

class RaylibRendererTest < Minitest::Test
  COLOR = { r: 10, g: 20, b: 30, a: 255 }.freeze
  NO_RADIUS = { top_left: 0, top_right: 0, bottom_left: 0, bottom_right: 0 }.freeze

  def setup
    @gl = RecordingBackend.new
    @renderer = Clayrb::Raylib::Renderer.new(backend: @gl)
  end

  BOX = { x: 1.4, y: 2.6, width: 100, height: 50 }.freeze

  def cmd(type, data = nil, box = BOX)
    { bounding_box: box, command_type: type, render_data: data, id: 0, z_index: 0, user_data: nil }
  end

  def test_measure_text_is_cached
    cfg = { font_id: 0, font_size: 10, letter_spacing: 0 }
    assert_equal [15.0, 10.0], @renderer.measure_text("abc", cfg)
    @renderer.measure_text("abc", cfg)
    assert_equal 1, @gl.names.count(:MeasureTextEx)
  end

  def test_measure_text_defaults_font_size
    @renderer.measure_text("a", { font_id: 0, font_size: 0, letter_spacing: 0 })
    assert_equal 20, @gl.calls.last[3]
  end

  def test_rectangle_square_and_rounded
    @renderer.render([cmd(:rectangle, rectangle: { background_color: COLOR, corner_radius: NO_RADIUS })])
    name, x, y, w, h, color = @gl.calls.last
    assert_equal [:DrawRectangle, 1, 3, 100, 50], [name, x, y, w, h]
    assert_equal [10, 20, 30, 255], [color.r, color.g, color.b, color.a]

    rounded = NO_RADIUS.transform_values { 10 }
    @renderer.render([cmd(:rectangle, rectangle: { background_color: COLOR, corner_radius: rounded })])
    name, _rect, roundness = @gl.calls.last
    assert_equal :DrawRectangleRounded, name
    assert_in_delta 0.4, roundness # radius*2 / min(w, h)
  end

  def test_border_draws_edges_and_corner_rings
    widths = { left: 2, right: 2, top: 2, bottom: 2, between_children: 0 }
    @renderer.render([cmd(:border, border: { color: COLOR, corner_radius: NO_RADIUS.transform_values { 5 }, width: widths })])
    assert_equal 4, @gl.names.count(:DrawRectangle)
    assert_equal 4, @gl.names.count(:DrawRing)
  end

  def test_text_and_scissor
    text = { string_contents: "hi", text_color: { r: 0, g: 0, b: 0, a: 0 }, font_id: 0, font_size: 16, letter_spacing: 1, line_height: 0 }
    @renderer.render([cmd(:scissor_start), cmd(:text, text: text), cmd(:scissor_end)])
    assert_equal %i[BeginScissorMode DrawTextEx EndScissorMode], @gl.names
    _, font, str, _pos, size, spacing, color = @gl.calls[1]
    assert_equal [:default_font, "hi", 16, 1], [font, str, size, spacing]
    assert_equal 255, color.a, "unset text color falls back to opaque black"
  end

  def test_image_requires_texture
    data = { image: { image_data: "not a texture", background_color: COLOR, corner_radius: NO_RADIUS } }
    @renderer.render([cmd(:image, data)])
    assert_empty @gl.calls
    data[:image][:image_data] = Raylib::Texture.new
    @renderer.render([cmd(:image, data)])
    assert_equal [:DrawTexturePro], @gl.names
  end

  def test_custom_handler
    seen = nil
    r = Clayrb::Raylib::Renderer.new(backend: @gl, on_custom: ->(c) { seen = c })
    r.render([cmd(:custom, custom: { custom_data: :thing })])
    assert_equal :thing, seen[:render_data][:custom][:custom_data]
  end
end

# Opens a real window. Opt in with CLAYRB_GUI_TESTS=1 (needs a display).
class RaylibWindowTest < Minitest::Test
  def test_renders_frames_and_screenshot
    skip "set CLAYRB_GUI_TESTS=1 to run" unless ENV["CLAYRB_GUI_TESTS"]

    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        frames = 0
        Clayrb::Raylib.run(width: 320, height: 200, title: "clayrb test", frames: 5, screenshot: "shot.png") do |w|
          ctx = Clayrb::Core::Context.new(width: w.width, height: w.height, measure_text: w.renderer.method(:measure_text))
          ui = Struct.new(:ctx) do
            def resize(w, h) = (ctx.make_current; Clayrb::Core::Raw.set_layout_dimensions([w, h]))
            def pointer(x, y, down:) = Clayrb::Core::Raw.set_pointer_state([x, y], down)
            def scroll(dx, dy, dt:) = Clayrb::Core::Raw.update_scroll_containers(false, [dx, dy], dt)
            def layout(&) = ctx.layout(&)
          end.new(ctx)
          w.frame(ui) do |raw|
            frames += 1
            raw.open_element
            raw.configure_open_element(layout: { sizing: { width: { type: :grow }, height: { type: :grow } } },
                                       background_color: [200, 50, 50, 255])
            raw.open_text_element("hello", font_size: 24, text_color: [255, 255, 255, 255])
            raw.close_element
          end
        end
        assert_equal 5, frames
        assert File.size?("shot.png"), "expected a screenshot"
      end
    end
  end
end
