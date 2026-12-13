# frozen_string_literal: true

require "test_helper"
require "open3"

class HiDPITest < Minitest::Test
  def setup
    @gl = RecordingBackend.new
    @font = Tempfile.create(["font", ".ttf"]).tap(&:close).path
  end

  def teardown = File.delete(@font)

  def load_sizes = @gl.calls.select { |c| c[0] == :LoadFontEx }.map { |c| c[2] }

  def test_fonts_rasterize_at_load_size_times_scale
    Clayrb::Raylib::Renderer.new(fonts: [@font], font_load_size: 40, scale: 2.5, backend: @gl)
    assert_equal [100], load_sizes
  end

  def test_scale_change_reloads_and_frees_owned_fonts_only
    passed_in = Raylib::Font.new
    r = Clayrb::Raylib::Renderer.new(fonts: [@font, passed_in], font_load_size: 40, backend: @gl)
    cfg = { font_id: 0, font_size: 10, letter_spacing: 0 }
    r.measure_text("abc", cfg)

    assert r.update_scale(2.0)
    assert_equal [40, 80], load_sizes
    assert_equal 1, @gl.names.count(:UnloadFont), "only the font the renderer loaded is unloaded"
    refute_same passed_in, @gl.calls.find { |c| c[0] == :UnloadFont }[1]
    assert_same passed_in, r.fonts[1]

    r.measure_text("abc", cfg)
    assert_equal 2, @gl.names.count(:MeasureTextEx), "measure cache is cleared on reload"
  end

  def test_tiny_or_invalid_scale_changes_are_ignored
    r = Clayrb::Raylib::Renderer.new(fonts: [@font], backend: @gl)
    refute r.update_scale(1.001)
    refute r.update_scale(0)
    assert_equal 1, load_sizes.size
  end

  def test_scale_without_path_fonts_does_not_reload
    r = Clayrb::Raylib::Renderer.new(backend: @gl)
    refute r.update_scale(2.0)
    assert_equal 2.0, r.scale
  end
end

# Issue (file browser): fonts were loaded with raylib's default glyph set
# (ASCII 32..126), so accented names and "…" rendered as "?".
class FontGlyphsTest < Minitest::Test
  def setup
    @gl = RecordingBackend.new
    @font = Tempfile.create(["font", ".ttf"]).tap(&:close).path
  end

  def teardown = File.delete(@font)

  def loaded_codepoints
    _, _, _, ptr, count = @gl.calls.reverse.find { |c| c[0] == :LoadFontEx }
    return nil if ptr.nil?

    ptr.read_array_of_int(count)
  end

  def test_default_glyphs_cover_latin_and_common_punctuation
    Clayrb::Raylib::Renderer.new(fonts: [@font], backend: @gl)
    cps = loaded_codepoints
    refute_nil cps, "expected an explicit codepoint list"
    ["A", "é", "ß", "Ł", "…", "–", "“", "€"].each do |ch|
      assert_includes cps, ch.ord, "missing #{ch}"
    end
  end

  def test_custom_codepoints_and_extra_text
    Clayrb::Raylib::Renderer.new(fonts: [@font], backend: @gl, codepoints: "日本語abc")
    cps = loaded_codepoints
    assert_includes cps, "日".ord
    assert_includes cps, "a".ord
  end

  def test_codepoints_survive_rescale
    r = Clayrb::Raylib::Renderer.new(fonts: [@font], backend: @gl, codepoints: 0x41..0x5A)
    r.update_scale(2.0)
    assert_equal (0x41..0x5A).to_a, loaded_codepoints
  end
end

class LibraryPathTest < Minitest::Test
  def with_env(value)
    old = ENV["CLAYRB_RAYLIB_LIB"]
    ENV["CLAYRB_RAYLIB_LIB"] = value
    yield
  ensure
    ENV["CLAYRB_RAYLIB_LIB"] = old
  end

  def test_precedence
    with_env(nil) do
      assert_match(/raylib-bindings.*libraylib/, Clayrb::Raylib.library_path)
      assert_equal "/opt/a.so", Clayrb::Raylib.library_path("/opt/a.so")
    end
    with_env("/opt/env.so") do
      assert_equal "/opt/env.so", Clayrb::Raylib.library_path
      assert_equal "/opt/arg.so", Clayrb::Raylib.library_path("/opt/arg.so")
    end
    with_env("libraylib.so.550") { assert_equal "libraylib.so.550", Clayrb::Raylib.library_path }
  end

  # load! keeps process state, so exercise it in subprocesses.
  def load_in_subprocess(env, code)
    lib = File.expand_path("../lib", __dir__)
    Open3.capture3(env, RbConfig.ruby, "-I#{lib}", "-rbundler/setup", "-rclayrb/raylib", "-e", code)
  end

  def test_missing_custom_library_raises
    _, err, status = load_in_subprocess({ "CLAYRB_RAYLIB_LIB" => "/nonexistent/libraylib.so" },
                                        "Clayrb::Raylib.load!")
    refute status.success?
    assert_match(%r{raylib library not found: /nonexistent/libraylib.so}, err)
  end

  def test_unloadable_library_raises_instead_of_warning
    _, err, status = load_in_subprocess({ "CLAYRB_RAYLIB_LIB" => "libdefinitely-not-raylib.so" },
                                        "Clayrb::Raylib.load!")
    refute status.success?
    assert_match(/failed to load raylib from libdefinitely-not-raylib.so/, err)
  end

  def test_custom_library_path_is_used_and_switching_is_refused
    bundled = Clayrb::Raylib.bundled_library_path
    out, err, status = load_in_subprocess({ "CLAYRB_RAYLIB_LIB" => bundled }, <<~RUBY)
      Clayrb::Raylib.load!
      Clayrb::Raylib.load!            # idempotent
      print Clayrb::Raylib.library
      begin
        Clayrb::Raylib.load!(lib: "/other/libraylib.so")
      rescue ArgumentError => e
        print "|", e.message
      end
    RUBY
    assert status.success?, err
    path, msg = out.split("|")
    assert_equal bundled, path
    assert_match(/can't switch/, msg)
  end
end
