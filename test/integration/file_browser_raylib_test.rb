# frozen_string_literal: true

require_relative "test_helper"
require "tmpdir"
require "minitest/mock"

begin
  require_relative "../../examples/file_browser/raylib_main"
  Clayrb::Raylib.load!
  RAYLIB_LOADABLE = true
rescue LoadError
  RAYLIB_LOADABLE = false
end

# RaylibMedia's texture lifecycle, with raylib's image/texture/window calls
# stubbed so no display or GPU is needed.
class FileBrowserRaylibMediaTest < Minitest::Test
  Entry = Struct.new(:path, :mtime, :size)
  Preview = Struct.new(:entry)

  def setup
    skip "raylib not loadable" unless RAYLIB_LOADABLE
    @log = []
    @next_id = 0
  end

  def preview(name) = Preview.new(Entry.new("/img/#{name}.png", Time.at(0), 1))

  # Nests Minitest stubs on ::Raylib, one per entry, around the block.
  def stub_raylib(stubs, &block)
    stubs.reduce(block) { |inner, (name, impl)| proc { Raylib.stub(name, impl, &inner) } }.call
  end

  # Each LoadImage decodes a 10x10 image; textures get ids 1, 2, ...
  def texture_stubs
    noop = ->(*) {}
    {
      LoadImage: lambda { |_path|
        Raylib::Image.new.tap do |img|
          img[:data] = FFI::Pointer.new(1)
          img[:width] = img[:height] = 10
        end
      },
      LoadTextureFromImage: ->(_img) { Raylib::Texture.new.tap { |t| t[:id] = @next_id += 1 } },
      IsTextureValid: ->(_t) { true },
      UnloadImage: noop, GenTextureMipmaps: noop, SetTextureFilter: noop,
      UnloadTexture: ->(t) { @log << [:UnloadTexture, t[:id]] }
    }
  end

  def test_lru_eviction_unloads_the_evicted_texture
    stub_raylib(texture_stubs) do
      media = FileBrowser::RaylibMedia.new(capacity: 2)
      media.fetch(preview("a"))
      media.fetch(preview("b"))
      media.fetch(preview("a")) # a is now most recent, b is oldest
      media.fetch(preview("c"))
      assert_equal 2, media.size
      assert_equal [[:UnloadTexture, 2]], @log, "b's texture is unloaded"
    end
  end

  def test_close_unloads_every_cached_texture
    stub_raylib(texture_stubs) do
      media = FileBrowser::RaylibMedia.new
      %w[a b c].each { media.fetch(preview(_1)) }
      media.close
      assert_equal [1, 2, 3], @log.map(&:last).sort
      assert_equal 0, media.size
      media.close
      assert_equal 3, @log.size, "nothing left to unload"
    end
  end

  # Issue: media was closed in an ensure outside Raylib.run, i.e. after
  # CloseWindow, so textures were unloaded with no GL context.
  def test_textures_are_unloaded_before_the_window_closes
    noop = ->(*) {}
    window = {
      SetConfigFlags: noop, InitWindow: noop, SetTargetFPS: noop, GetWindowScaleDPI: -> { Raylib::Vector2.create(1, 1) },
      LoadFontEx: ->(*) { Raylib::Font.new }, UnloadFont: noop, GetFontDefault: -> { Raylib::Font.new },
      SetWindowMinSize: noop, SetExitKey: noop, GetScreenWidth: -> { 800 }, GetScreenHeight: -> { 600 },
      IsWindowReady: -> { true }, CloseWindow: -> { @log << :CloseWindow }
    }
    # One "frame" that shows an image preview, then the window closes.
    one_frame = ->(_window, app, *_rest, **) { app.media.fetch(preview("a")) }

    Dir.mktmpdir do |dir|
      stub_raylib(window.merge(texture_stubs)) do
        FileBrowser::RaylibMain.stub(:loop_frames, one_frame) { FileBrowser::RaylibMain.run(dir) }
      end
    end
    assert_equal [[:UnloadTexture, 1], :CloseWindow], @log
  end
end
