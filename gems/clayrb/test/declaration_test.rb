# frozen_string_literal: true

require "test_helper"

# Pure translation from DSL options to core declarations - no clay calls.
class DeclarationTest < Minitest::Test
  D = Clayrb::Declaration

  def test_sizing_values
    decl = D.element(width: :grow, height: 10)
    assert_equal({ type: :grow, size: { min_max: [0, 0] } }, decl[:layout][:sizing][:width])
    assert_equal({ type: :fixed, size: { min_max: [10, 10] } }, decl[:layout][:sizing][:height])
    assert_equal({ type: :percent, size: { min_max: [0, 0], percent: 0.25 } }, D.element(width: "25%")[:layout][:sizing][:width])
    assert_equal({ type: :grow, size: { min_max: [5, 9] } }, D.element(width: Clayrb::Sizing.grow(min: 5, max: 9))[:layout][:sizing][:width])
    assert_raises(ArgumentError) { D.element(width: :huge) }
  end

  # Sizing axes are applied over a base field by field, so each must be
  # complete (type and size) to replace the base's axis.
  def test_raw_sizing_hashes_are_completed
    sizing = ->(v) { D.element(width: v)[:layout][:sizing][:width] }
    assert_equal({ type: :grow, size: { min_max: [0, 0] } }, sizing.({ type: :grow }))
    assert_equal({ type: :fit, size: { min_max: [4, 0] } }, sizing.({ size: { min_max: [4] } }))
    assert_equal({ type: :grow, size: { min_max: { min: 0, max: 8 } } }, sizing.({ type: :grow, size: { min_max: { max: 8 } } }))
    assert_equal({ type: :percent, size: { min_max: [0, 0], percent: 0.5 } }, sizing.({ type: :percent, size: { percent: 0.5 } }))
  end

  def test_deep_merge_replaces_sizing_axes_whole
    base = D.element(width: 10, height: 1, padding: 1)
    merged = D.deep_merge(base, D.element(width: :grow, gap: 2))
    assert_equal({ width: { type: :grow, size: { min_max: [0, 0] } }, height: { type: :fixed, size: { min_max: [1, 1] } } },
                 merged[:layout][:sizing])
    assert_equal [1, 2], merged[:layout].values_at(:padding, :child_gap)
    merged = D.deep_merge(D.element(width: "50%"), D.element(width: 6))
    assert_equal({ type: :fixed, size: { min_max: [6, 6] } }, merged[:layout][:sizing][:width])
  end

  def test_padding_shorthands_follow_css_order
    assert_equal 3, D.padding(3)
    assert_equal({ left: 2, right: 2, top: 1, bottom: 1 }, D.padding([1, 2]))
    assert_equal({ left: 2, right: 2, top: 1, bottom: 3 }, D.padding([1, 2, 3]))
    assert_equal({ left: 4, right: 2, top: 1, bottom: 3 }, D.padding([1, 2, 3, 4]))
    assert_equal({ left: 5, right: 5, top: 1, bottom: 0 }, D.padding(x: 5, top: 1))
  end

  def test_direction_and_alignment
    decl = D.element(direction: :column, align: :center)
    assert_equal :top_to_bottom, decl[:layout][:layout_direction]
    assert_equal({ x: :center, y: :center }, decl[:layout][:child_alignment])
    assert_equal({ x: :right, y: :bottom }, D.element(align: %i[right bottom])[:layout][:child_alignment])
    assert_equal({ x: :left }, D.element(align_x: :left)[:layout][:child_alignment])
    assert_raises(ArgumentError) { D.element(align_x: :top) }
    assert_raises(ArgumentError) { D.element(direction: :up) }
  end

  def test_border
    assert_equal({ color: [255, 0, 0, 255], width: { left: 2, right: 2, top: 2, bottom: 2 } },
                 D.element(border: { color: "#f00", width: 2 })[:border])
    assert_equal 1, D.element(border: { between: 1 })[:border][:width][:between_children]
    assert_equal({ color: [255, 255, 255, 255], width: { left: 1, right: 1, top: 1, bottom: 1 } },
                 D.element(border: {})[:border], "standalone border: white, width 1")
  end

  def test_border_overrides_leave_omitted_fields_unset
    assert_equal({ color: [255, 0, 0, 255] }, D.override(border: { color: "#f00" })[:border])
    assert_equal({ width: { between_children: 2 } }, D.override(border: { between: 2 })[:border])
    assert_equal({ width: { left: 1, right: 1, top: 1, bottom: 1 }, color: [255, 0, 0, 255] },
                 D.border_defaults({ color: [255, 0, 0, 255] }))
  end

  def test_floating
    f = D.element(floating: { to: :root, offset: [1, 2], z: 3, attach: %i[center_center center_center] })[:floating]
    assert_equal({ attach_to: :root, offset: [1, 2], z_index: 3,
                   attach_points: { element: :center_center, parent: :center_center } }, f)
    assert_equal 42, D.floating(to: :element, parent: { id: 42 })[:parent_id]
    assert_equal 42, D.floating(to: :element, parent: 42)[:parent_id]
    assert_equal 42, D.floating(to: :element, parent: Clayrb::Core::Structs::ElementId.new(id: 42))[:parent_id]
  end

  def test_floating_named_parent_uses_the_resolver
    resolve = ->(id) { id == [:row, 2] ? 7 : 9 }
    assert_equal 7, D.element({ floating: { to: :element, parent: [:row, 2] } }, resolve)[:floating][:parent_id]
    assert_equal 9, D.floating({ to: :element, parent: :sidebar }, resolve)[:parent_id]
    err = assert_raises(ArgumentError) { D.floating(to: :element, parent: :sidebar) }
    assert_match(/named id/, err.message)
    assert_raises(ArgumentError) { Clayrb::Style.new(floating: { to: :element, parent: "sidebar" }) }
    assert_raises(ArgumentError) { D.floating(to: :element, parent: 1.5) }
  end

  def test_passthrough_objects
    obj = Object.new
    decl = D.element(image: obj, custom: obj, user_data: obj, aspect_ratio: 1.5)
    assert_same obj, decl[:image][:image_data]
    assert_same obj, decl[:custom][:custom_data]
    assert_same obj, decl[:user_data]
    assert_equal({ aspect_ratio: 1.5 }, decl[:aspect_ratio])
  end

  def test_text_options
    assert_equal({ text_color: [255, 255, 255, 255], font_size: 18, font_id: 1, letter_spacing: 2,
                   line_height: 20, wrap_mode: :none, text_alignment: :center },
                 D.text(color: :white, size: 18, font: 1, spacing: 2, line_height: 20, wrap: :none, align: :center))
  end

  def test_unknown_options_are_rejected
    err = assert_raises(ArgumentError) { D.element(colour: :red) }
    assert_match(/unknown element option\(s\) :colour/, err.message)
    assert_raises(ArgumentError) { D.text(bg: :red) }
  end

  def test_deep_merge_does_not_merge_into_user_objects
    a = { layout: { padding: 1 }, user_data: { x: 1 } }
    b = { layout: { child_gap: 2 }, user_data: { y: 2 } }
    assert_equal({ layout: { padding: 1, child_gap: 2 }, user_data: { y: 2 } }, D.deep_merge(a, b))
  end
end

class ColorTest < Minitest::Test
  C = Clayrb::Color

  def test_forms
    assert_equal [1, 2, 3, 255], C[1, 2, 3]
    assert_equal [1, 2, 3, 4], C[[1, 2, 3, 4]]
    assert_equal [255, 136, 0, 255], C["#f80"]
    assert_equal [255, 136, 0, 204], C["#ff8800cc"]
    assert_equal [255, 255, 255, 255], C[:white]
    assert_equal [1, 2, 3, 255], C[{ r: 1, g: 2, b: 3 }]
  end

  def test_does_not_freeze_callers_array
    mine = [1, 2, 3, 4]
    C[mine]
    refute mine.frozen?
  end

  def test_errors
    assert_raises(ArgumentError) { C[:chartreuse] }
    assert_raises(ArgumentError) { C["#12"] }
    assert_raises(ArgumentError) { C[[1, 2]] }
  end
end

class StyleTest < Minitest::Test
  def test_styles_are_frozen_and_composable
    base = Clayrb::Style.new(padding: 1, bg: :black)
    assert base.frozen?
    assert base.to_declaration.frozen?
    combined = base + { gap: 2, bg: :white }
    assert_equal({ layout: { padding: 1, child_gap: 2 }, background_color: [255, 255, 255, 255] }, combined.to_declaration)
    assert_equal :black, base.options[:bg], "merge must not mutate the original"
  end

  def test_styles_are_precompiled_to_c_structs
    style = Clayrb::Style.new(padding: 1, bg: :black)
    assert_kind_of Clayrb::Core::Structs::ElementDeclaration, style.to_core
    assert_equal 1, style.to_core.to_h[:layout][:padding][:left]
    assert_kind_of Clayrb::Core::Structs::TextElementConfig, Clayrb::Style.text(size: 3).to_core
  end

  def test_invalid_style_fails_at_definition_time
    assert_raises(ArgumentError) { Clayrb::Style.new(bogus: 1) }
  end

  def test_style_border_defaults_to_width_1
    assert_equal 1, Clayrb::Style.new(border: { color: :red }).to_core.to_h[:border][:width][:left]
  end

  def test_text_style
    assert_equal({ text_color: [255, 0, 0, 255], font_size: 12 }, Clayrb::Style.text(color: "#f00", size: 12).to_declaration)
  end
end
