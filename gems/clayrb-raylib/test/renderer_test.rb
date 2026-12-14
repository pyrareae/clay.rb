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

  def clip(x, y, w, h) = cmd(:scissor_start, nil, { x: x, y: y, width: w, height: h })

  def scissor_calls = @gl.calls.select { |c| %i[BeginScissorMode EndScissorMode].include?(c[0]) }

  def test_nested_clips_intersect_and_restore_the_outer_clip
    @renderer.render([clip(10, 10, 100, 100), clip(50, 0, 100, 40), cmd(:scissor_end), cmd(:scissor_end)])
    assert_equal [[:BeginScissorMode, 10, 10, 100, 100],
                  [:BeginScissorMode, 50, 10, 60, 30],   # intersected with the outer clip
                  [:BeginScissorMode, 10, 10, 100, 100], # inner end re-applies the outer clip
                  [:EndScissorMode]], scissor_calls
  end

  def test_nested_clip_rounds_like_a_single_clip
    @renderer.render([clip(0.4, 0.6, 200.2, 200.2), clip(1.4, 2.6, 100, 50), cmd(:scissor_end), cmd(:scissor_end)])
    assert_equal [:BeginScissorMode, 1, 3, 100, 50], scissor_calls[1]
  end

  def test_disjoint_clips_give_an_empty_scissor
    @renderer.render([clip(0, 0, 10, 10), clip(50, 50, 10, 10), cmd(:scissor_end), cmd(:scissor_end)])
    _, x, y, w, h = scissor_calls[1]
    assert_equal [0, 0], [w, h]
    assert_equal [50, 50], [x, y]
  end

  def test_unbalanced_scissor_end_is_harmless
    @renderer.render([cmd(:scissor_end), clip(0, 0, 10, 10), cmd(:scissor_end), cmd(:scissor_end)])
    assert_equal %i[EndScissorMode BeginScissorMode EndScissorMode EndScissorMode], @gl.names
  end

  def test_each_render_starts_with_an_empty_clip_stack
    @renderer.render([clip(0, 0, 10, 10)]) # left open
    @renderer.render([clip(20, 20, 30, 30), cmd(:scissor_end)])
    assert_equal [[:BeginScissorMode, 0, 0, 10, 10],
                  [:BeginScissorMode, 20, 20, 30, 30],
                  [:EndScissorMode]], scissor_calls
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
  def setup
    skip "set CLAYRB_GUI_TESTS=1 to run" unless ENV["CLAYRB_GUI_TESTS"]
  end

  def raw_ui(window)
    ctx = Clayrb::Core::Context.new(width: window.width, height: window.height,
                                    measure_text: window.renderer.method(:measure_text))
    Struct.new(:ctx) do
      def resize(w, h) = (ctx.make_current; Clayrb::Core::Raw.set_layout_dimensions([w, h]))
      def pointer(x, y, down:) = Clayrb::Core::Raw.set_pointer_state([x, y], down)
      def scroll(dx, dy, dt:) = Clayrb::Core::Raw.update_scroll_containers(false, [dx, dy], dt)
      def layout(&) = ctx.layout(&)
    end.new(ctx)
  end

  def red_frame(raw)
    raw.open_element
    raw.configure_open_element(layout: { sizing: { width: { type: :grow }, height: { type: :grow } } },
                               background_color: [200, 50, 50, 255])
    raw.close_element
  end

  # Issue (file browser): raylib's TakeScreenshot keeps only the basename and
  # writes to the working directory, so screenshot: "/some/dir/x.png" was lost.
  def test_screenshot_honours_the_full_path
    Dir.mktmpdir do |out|
      Dir.mktmpdir do |cwd|
        path = File.join(out, "nested", "shot.png")
        Dir.chdir(cwd) do
          Clayrb::Raylib.run(width: 200, height: 100, title: "shot", frames: 2, screenshot: path) do |w|
            w.frame(raw_ui(w)) { |raw| red_frame(raw) }
          end
        end
        assert File.size?(path), "screenshot should be written to #{path}"
        image = Raylib.LoadImage(path)
        pixel = Raylib.GetImageColor(image, image.width / 2, image.height / 2)
        Raylib.UnloadImage(image)
        assert_equal [200, 50, 50], [pixel.r, pixel.g, pixel.b], "screenshot shows the drawn frame"
        assert_empty Dir.children(cwd), "nothing written to the working directory"
      end
    end
  end

  # Issue (file browser): Window#frame owns the whole loop - no way to handle
  # input, time phases or stop on your own terms.
  def test_step_runs_one_frame_and_reports_timings
    stats = []
    Clayrb::Raylib.run(width: 200, height: 100, title: "step") do |w|
      ui = raw_ui(w)
      3.times { stats << w.step(ui) { |raw| red_frame(raw) } }
      assert w.open?
    end
    assert_equal [1, 2, 3], stats.map(&:frame)
    assert stats.all? { |s| s.layout_ms >= 0 && s.render_ms >= 0 && s.commands == 1 }
  end

  # Issue (file browser): JPEG silently fails with the bundled raylib.
  def test_load_texture_explains_unsupported_formats
    Dir.mktmpdir do |dir|
      jpg = File.join(dir, "x.jpg")
      File.binwrite(jpg, "\xFF\xD8\xFF\xE0".b + ("\0" * 64))
      Clayrb::Raylib.run(width: 100, height: 100, title: "tex") do |_w|
        err = assert_raises(Clayrb::Raylib::ImageLoadError) { Clayrb::Raylib.load_texture(jpg) }
        assert_match(/CLAYRB_RAYLIB_LIB/, err.message)
        assert_raises(Clayrb::Raylib::ImageLoadError) { Clayrb::Raylib.load_texture(File.join(dir, "missing.png")) }
      end
    end
  end
end

class RaylibWindowSmokeTest < Minitest::Test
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
