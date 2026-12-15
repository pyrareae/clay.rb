# frozen_string_literal: true

require "test_helper"

class ThemeTest < Minitest::Test
  include UITestHelpers

  DARK = Clayrb::Theme.new(
    name: :dark,
    colors: { surface: "#313244", text: "#cdd6f4", accent: :blue, link: :accent },
    sizes: { sm: 1, md: 2, row: 3, body: 16 },
    fonts: { mono: 1 },
    styles: {
      card: { bg: :surface, padding: :sm },
      muted: Clayrb::Style.text(color: :text, size: :body)
    }
  )
  LIGHT = DARK.merge(name: :light, colors: { surface: "#eff1f5", blue: "#1e66f5" })

  CARD = Clayrb::Style.new(bg: :surface, padding: :md, width: :grow, height: :row)

  def setup
    @ui = Clayrb::UI.new(width: 40, height: 10, measure_text: MONO, theme: DARK)
  end

  def bg(cmd) = cmd[:render_data][:rectangle][:background_color].values_at(:r, :g, :b, :a).map(&:to_i)
  def text_cfg(cmds) = cmds.find { |c| c[:command_type] == :text }[:render_data][:text]

  # --- Theme lookups ---------------------------------------------------------

  def test_lookups_aliases_and_inheritance
    assert_equal [0x31, 0x32, 0x44, 255], DARK.color(:surface)
    assert_equal Clayrb::Color::NAMED[:blue], DARK.color(:link), "aliases chain to DEFAULT's named colors"
    assert_equal [0x1e, 0x66, 0xf5, 255], LIGHT.color(:link), "an alias resolves against the child's override"
    assert_equal [0xcd, 0xd6, 0xf4, 255], LIGHT.color(:text), "inherited from the parent"
    assert_equal 2, LIGHT.size(:md)
    assert_equal 1, LIGHT.font(:mono)
    assert_same DARK.style(:card), LIGHT.style(:card)
    assert_includes LIGHT.tokens(:colors), :red
    assert LIGHT.key?(:sizes, :row)
    refute LIGHT.key?(:sizes, :huge)
  end

  def test_unknown_tokens_name_the_theme_and_known_tokens
    err = assert_raises(Clayrb::Theme::UnknownToken) { DARK.size(:huge) }
    assert_match(/unknown size token :huge in #<Clayrb::Theme dark> \(known: sm, md, row, body\)/, err.message)
    broken = DARK.merge(colors: { bad: :nope })
    err = assert_raises(Clayrb::Theme::UnknownToken) { broken.color(:bad) }
    assert_match(/:nope \(aliased by :bad\)/, err.message)
  end

  def test_alias_cycles_raise
    cyclic = Clayrb::Theme.new(sizes: { a: :b, b: :a })
    assert_raises(ArgumentError) { cyclic.size(:a) }
  end

  def test_rejects_bad_values
    assert_raises(ArgumentError) { Clayrb::Theme.new(sizes: { a: "big" }) }
    assert_raises(ArgumentError) { Clayrb::Theme.new(colors: { a: "#zz" }) }
  end

  def test_resolution_leaves_plain_options_untouched
    opts = { bg: [1, 2, 3, 4], padding: [1, 2], width: :grow, border: { color: "#fff", width: 1 } }
    assert_same opts, DARK.resolve_element(opts)
    text = { color: "#fff", size: 3 }
    assert_same text, DARK.resolve_text(text)
  end

  def test_resolves_tokens_everywhere_they_are_accepted
    out = DARK.resolve_element(
      bg: :surface, width: :row, height: :fit, gap: :sm, radius: { top_left: :md, top_right: 1 },
      padding: [:sm, :md], border: { color: :accent, width: { left: :md }, between: :sm }
    )
    assert_equal DARK.color(:surface), out[:bg]
    assert_equal 3, out[:width]
    assert_equal :fit, out[:height]
    assert_equal 1, out[:gap]
    assert_equal({ top_left: 2, top_right: 1 }, out[:radius])
    assert_equal [1, 2], out[:padding]
    assert_equal({ color: DARK.color(:blue), width: { left: 2 }, between: 1 }, out[:border])
    assert_equal({ color: DARK.color(:text), font: 1, size: 16, wrap: :none },
                 DARK.resolve_text(color: :text, font: :mono, size: :body, wrap: :none))
  end

  # --- Styles ------------------------------------------------------------------

  def test_styles_compile_once_per_theme
    assert CARD.themed?
    assert_same CARD.to_core(DARK), CARD.to_core(DARK)
    refute_same CARD.to_core(DARK), CARD.to_core(LIGHT)
    assert_equal [0x31, 0x32, 0x44, 255], CARD.to_declaration(DARK)[:background_color]
  end

  def test_plain_styles_are_shared_across_themes
    plain = Clayrb::Style.new(bg: "#123456", padding: 1)
    refute plain.themed?
    assert_same plain.to_core(DARK), plain.to_core(LIGHT)
  end

  def test_styles_with_only_named_colors_follow_a_theme_redefining_them
    blue = Clayrb::Style.new(bg: :blue)
    assert_equal Clayrb::Color::NAMED[:blue], blue.to_declaration[:background_color]
    assert_equal LIGHT.color(:blue), blue.to_declaration(LIGHT)[:background_color]
  end

  def test_style_validation_is_still_eager
    assert_raises(ArgumentError) { Clayrb::Style.new(bogus: 1) }
    assert_raises(ArgumentError) { Clayrb::Style.new(padding: "x") }
    assert_raises(ArgumentError) { Clayrb::Style.text(colour: :red) }
  end

  def test_tokens_unknown_to_the_theme_raise_at_use
    style = Clayrb::Style.new(bg: :nowhere)
    assert_raises(Clayrb::Theme::UnknownToken) { @ui.layout { |c| c.box(style) } }
  end

  # --- Builder -------------------------------------------------------------

  def test_box_resolves_style_and_override_tokens
    cmds = @ui.layout { |c| c.box(:a, CARD) { c.box(:b, width: :md, height: :sm, bg: :accent) } }
    assert_equal [[:rectangle, 0, 0, 40, 3], [:rectangle, 2, 2, 2, 1]], rects(cmds)
    assert_equal [0x31, 0x32, 0x44, 255], bg(cmds[0])
    assert_equal Clayrb::Color::NAMED[:blue].map(&:to_i), bg(cmds[1])
  end

  def test_switching_theme_takes_effect_next_frame
    frame = ->(c) { c.box(:a, CARD) }
    assert_equal [0x31, 0x32, 0x44, 255], bg(@ui.layout(&frame).first)
    @ui.theme = LIGHT
    assert_equal [0xef, 0xf1, 0xf5, 255], bg(@ui.layout(&frame).first)
    assert_raises(ArgumentError) { @ui.theme = :light }
  end

  def test_theme_styles_by_name
    cmds = @ui.layout { |c| c.box(:a, :card) { c.text "hi", :muted } }
    assert_equal [0x31, 0x32, 0x44, 255], bg(cmds.first)
    assert_equal 16, text_cfg(cmds)[:font_size]
    assert_raises(ArgumentError) { @ui.layout { |c| c.box(:a, :muted) } }
    assert_raises(ArgumentError) { @ui.layout { |c| c.text "x", :card } }
  end

  def test_hover_accepts_tokens_and_theme_styles
    @ui.layout { |c| c.box(:btn, width: 5, height: 1) }
    @ui.pointer(1, 0)
    cmds = @ui.layout { |c| c.box(:btn, width: 5, height: 1, bg: :red, hover: { bg: :surface }) }
    assert_equal [0x31, 0x32, 0x44, 255], bg(cmds.first)
    cmds = @ui.layout { |c| c.box(:btn, width: 5, height: 1, bg: :red, hover: :card) }
    assert_equal [0x31, 0x32, 0x44, 255], bg(cmds.first)
  end

  def test_with_theme_scopes_a_subtree
    cmds = @ui.layout do |c|
      c.box(:a, CARD)
      c.with_theme(LIGHT) { c.box(:b, CARD) }
      c.box(:c, CARD)
      assert_same DARK, c.theme
    end
    assert_equal [[0x31, 0x32, 0x44, 255], [0xef, 0xf1, 0xf5, 255], [0x31, 0x32, 0x44, 255]], cmds.map { |x| bg(x) }
  end

  def test_with_theme_restores_after_errors
    builder = nil
    assert_raises(RuntimeError) do
      @ui.layout { |c| builder = c; c.with_theme(LIGHT) { raise "boom" } }
    end
    assert_same DARK, builder.theme
  end

  def test_text_and_font_tokens
    cmds = @ui.layout { |c| c.text "x", color: :text, font: :mono, size: :body }
    cfg = text_cfg(cmds)
    assert_equal [1, 16, 0xcd], [cfg[:font_id], cfg[:font_size], cfg[:text_color][:r].to_i]
  end

  # --- Inherited text defaults --------------------------------------------------

  def test_text_defaults_cascade_and_layer
    seen = []
    cmds = @ui.layout do |c|
      c.box(text: { color: :text, size: :body }) do
        seen << c.text_default.options
        c.text "a"
        c.box(text: { color: :accent }) do
          c.text "b"
          c.text "c", size: 3
          c.text "d", :muted
        end
        c.text "e"
      end
      c.text "f"
      seen << c.text_default
    end
    texts = cmds.select { |x| x[:command_type] == :text }.to_h do |x|
      t = x[:render_data][:text]
      [t[:string_contents], [t[:text_color][:r].to_i, t[:font_size]]]
    end
    assert_equal({ "a" => [0xcd, 16], "b" => [38, 16], "c" => [38, 3], "d" => [0xcd, 16],
                   "e" => [0xcd, 16], "f" => [0, 0] }, texts)
    assert_equal [{ color: :text, size: :body }, nil], seen
  end

  def test_style_text_defaults
    panel = Clayrb::Style.new(bg: :surface, text: { color: :accent, size: 2 })
    cmds = @ui.layout { |c| c.box(panel, text: { size: 5 }) { c.text "a" } }
    cfg = text_cfg(cmds)
    assert_equal [38, 5], [cfg[:text_color][:r].to_i, cfg[:font_size]]
    assert_equal({ color: :accent, size: 4 }, (panel + { text: { size: 4 } }).text.options)
  end

  def test_text_defaults_follow_the_theme
    panel = Clayrb::Style.new(text: { color: :link })
    frame = ->(c) { c.box(panel) { c.text "a" } }
    assert_equal 38, text_cfg(@ui.layout(&frame))[:text_color][:r].to_i
    @ui.theme = LIGHT
    assert_equal 0x1e, text_cfg(@ui.layout(&frame))[:text_color][:r].to_i
  end

  def test_text_defaults_are_reset_after_errors
    builder = nil
    assert_raises(RuntimeError) do
      @ui.layout { |c| builder = c; c.box(text: { size: 9 }) { raise "boom" } }
    end
    assert_nil builder.text_default
    cmds = @ui.layout { |c| c.text "a" }
    assert_equal 0, text_cfg(cmds)[:font_size]
  end
end
