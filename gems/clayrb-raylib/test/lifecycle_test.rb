# frozen_string_literal: true

require "test_helper"
require "minitest/mock"

# GPU resources (font textures) have to be freed while the GL context exists.
class RendererCloseTest < Minitest::Test
  def setup
    @gl = RecordingBackend.new
    @font = Tempfile.create(["font", ".ttf"]).tap(&:close).path
  end

  def teardown = File.delete(@font)

  def unloaded = @gl.calls.select { |c| c[0] == :UnloadFont }.map { |c| c[1] }

  def test_close_unloads_owned_fonts_once
    passed_in = Raylib::Font.new
    r = Clayrb::Raylib::Renderer.new(fonts: [@font, passed_in, @font], backend: @gl)
    owned = [r.fonts[0], r.fonts[2]]

    r.close
    assert_equal 2, unloaded.size
    owned.each { |f| assert(unloaded.any? { |u| u.equal?(f) }) }
    refute(unloaded.any? { |u| u.equal?(passed_in) }, "fonts passed in are the caller's")

    r.close
    assert_equal 2, unloaded.size, "close is idempotent"
  end

  def test_close_leaves_the_default_font_alone
    Clayrb::Raylib::Renderer.new(backend: @gl).close
    assert_empty unloaded
  end
end

# Raylib.run with every window/GPU call stubbed, so no display is needed.
class RunTeardownTest < Minitest::Test
  R = ::Raylib

  def setup
    Clayrb::Raylib.load!
    @font = Tempfile.create(["font", ".ttf"]).tap(&:close).path
    @log = []
  end

  def teardown = File.delete(@font)

  # Nests Minitest stubs on ::Raylib, one per entry, around the block.
  def stub_raylib(stubs, &block)
    stubs.reduce(block) { |inner, (name, impl)| proc { R.stub(name, impl, &inner) } }.call
  end

  def window_stubs
    noop = ->(*) {}
    {
      SetConfigFlags: noop, InitWindow: noop, SetTargetFPS: noop, SetTextureFilter: noop,
      LoadFontEx: ->(*) { R::Font.new },
      UnloadFont: ->(_f) { @log << :UnloadFont },
      IsWindowReady: -> { true },
      CloseWindow: -> { @log << :CloseWindow }
    }
  end

  def test_fonts_are_unloaded_before_the_window_closes
    stub_raylib(window_stubs) do
      Clayrb::Raylib.run(fonts: [@font], hidpi: false) { |_w| }
    end
    assert_equal %i[UnloadFont CloseWindow], @log
  end

  def test_window_still_closes_when_the_block_raises
    stub_raylib(window_stubs) do
      assert_raises(RuntimeError) { Clayrb::Raylib.run(fonts: [@font], hidpi: false) { raise "boom" } }
    end
    assert_equal %i[UnloadFont CloseWindow], @log
  end
end
