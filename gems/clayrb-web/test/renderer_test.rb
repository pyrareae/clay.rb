# frozen_string_literal: true

require_relative "test_helper"

class RendererTest < Minitest::Test
  include WebTestHelpers
  E = Clayrb::Web::Encoder

  def setup
    @drawer = FakeDrawer.new
    @renderer = Clayrb::Web::Renderer.new(@drawer, line_height: 1.5)
  end

  def config(size: 20, line_height: 0) = { font_id: 0, font_size: size, letter_spacing: 0, line_height: line_height }

  def test_measure_uses_line_height_factor_and_caches
    assert_equal [50.0, 30], @renderer.measure_text("hello", config)
    assert_equal [50.0, 30], @renderer.measure_text("hello", config)
    assert_equal 1, @drawer.measured.size
  end

  def test_measure_respects_config_line_height_and_default_size
    assert_equal [20.0, 40], @renderer.measure_text("hi", config(line_height: 40))
    _, h = @renderer.measure_text("hi", config(size: 0))
    assert_equal (E::DEFAULT_FONT_SIZE * 1.5).round, h
    assert_equal E::DEFAULT_FONT_SIZE, @drawer.measured.last[2]
  end

  def test_reset_measure_cache
    @renderer.measure_text("a", config)
    @renderer.reset_measure_cache
    @renderer.measure_text("a", config)
    assert_equal 2, @drawer.measured.size
  end

  def test_render_draws_one_cleared_batch
    @renderer.render([cmd(:scissor_start, 0, 0, 1, 1, clip: {}), cmd(:scissor_end, 0, 0, 0, 0, clip: {})])
    assert_equal [[[E::CLIP, 0, 0, 1, 1, E::UNCLIP], [], true]], @drawer.draws
  end

  def test_custom_commands_split_the_batch_in_order
    seen = []
    renderer = Clayrb::Web::Renderer.new(@drawer, on_custom: ->(c, ctx) { seen << [c[:id], ctx, @drawer.draws.size] })
    renderer.render([cmd(:scissor_end, 0, 0, 0, 0, clip: {}), cmd(:custom, 0, 0, 1, 1, custom: {}),
                     cmd(:scissor_end, 0, 0, 0, 0, clip: {})])
    assert_equal [[0, :ctx, 1]], seen
    assert_equal [[[E::UNCLIP], [], true], [[E::UNCLIP], [], false]], @drawer.draws
  end

  def test_load_image
    image = @renderer.load_image("cat.png")
    assert_equal 0, image.web_image_handle
    assert_equal ["cat.png"], @drawer.images
  end

  def test_works_as_clay_measure_text_with_the_dsl
    require "clayrb"
    ui = Clayrb::UI.new(width: 200, height: 100, measure_text: @renderer)
    commands = ui.layout { |c| c.box(:root, padding: 4) { c.text "hello", size: 20 } }
    text = commands.find { |c| c[:command_type] == :text }
    assert_equal 50.0, text[:bounding_box][:width]
    assert_equal 30.0, text[:bounding_box][:height]
    @renderer.render(commands)
    assert_equal E::TEXT, @drawer.draws.last[0][0]
    assert_equal ["hello"], @drawer.draws.last[1]
  end
end
