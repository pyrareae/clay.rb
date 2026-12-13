# frozen_string_literal: true

require "test_helper"

# Clayrb::Core::Structs::* - convert a Hash to a C struct once, reuse it.
class StructsTest < Minitest::Test
  include CoreTestHelpers
  S = Clayrb::Core::Structs

  def setup
    @ctx = new_context
  end

  def test_every_clay_struct_has_a_class
    assert_operator S::ElementDeclaration, :<, Clayrb::Core::Struct
    assert S.const_defined?(:Color)
    assert S.const_defined?(:TextElementConfig)
    assert S.const_defined?(:ElementId)
  end

  def test_round_trip_and_frozen
    c = S::Color.new([1, 2, 3, 4])
    assert_equal({ r: 1.0, g: 2.0, b: 3.0, a: 4.0 }, c.to_h)
    assert c.frozen?
    assert_equal({ r: 0.0, g: 0.0, b: 0.0, a: 0.0 }, S::Color.new.to_h)
    assert_raises(FrozenError) { c.send(:initialize, [9, 9, 9, 9]) }
  end

  def test_validation_happens_at_construction
    assert_raises(ArgumentError) { S::ElementDeclaration.new(bogus: 1) }
    assert_raises(RangeError) { S::Padding.new(-1) }
  end

  def test_precompiled_declaration_matches_hash
    decl = { layout: { sizing: { width: fixed(6), height: fixed(2) }, padding: 1 },
             background_color: [10, 20, 30, 255], corner_radius: 1 }
    pre = S::ElementDeclaration.new(decl)
    from_hash = @ctx.layout { element(decl) }.to_a
    from_pre = @ctx.layout { Raw.open_element; Raw.configure_open_element(pre); Raw.close_element }.to_a
    assert_equal from_hash, from_pre
  end

  def test_precompiled_structs_nest_inside_hashes
    red = S::Color.new([255, 0, 0, 255])
    cmds = @ctx.layout { element(layout: { sizing: { width: fixed(1), height: fixed(1) } }, background_color: red) }
    assert_equal 255.0, cmds.first[:render_data][:rectangle][:background_color][:r]
  end

  def test_wrong_struct_type_raises
    err = assert_raises(TypeError) do
      @ctx.layout { element(background_color: S::Padding.new(1)) }
    end
    assert_match(/expected Structs::Color, got Structs::Padding/, err.message)
    assert_raises(TypeError) { @ctx.layout { element(layout: Object.new) } }
  end

  def test_owned_strings_and_objects_survive_gc_across_frames
    payload = Object.new
    pre = S::ElementDeclaration.new(
      id: Raw.hash_string("owned", 0, 0),
      layout: { sizing: { width: fixed(2), height: fixed(2) } },
      background_color: [1, 1, 1, 255], user_data: payload
    )
    payload_id = payload.object_id
    payload = nil # rubocop:disable Lint/UselessAssignment
    GC.start
    3.times do
      cmds = @ctx.layout { Raw.open_element; Raw.configure_open_element(pre); Raw.close_element }
      GC.start
      assert_equal payload_id, cmds.first[:user_data].object_id
    end
    assert_equal "owned", pre.to_h[:id][:string_id]
    assert Raw.get_element_data(Raw.hash_string("owned", 0, 0))[:found]
  end

  def test_survives_gc_compaction
    skip "GC.compact unsupported" unless GC.respond_to?(:verify_compaction_references)

    payloads = Array.new(50) { |i| "payload #{i}" }
    pres = payloads.map do |pl|
      S::ElementDeclaration.new(layout: { sizing: { width: fixed(1), height: fixed(1) } },
                                background_color: [1, 1, 1, 255], user_data: pl)
    end
    GC.verify_compaction_references(expand_heap: true, toward: :empty)
    cmds = @ctx.layout { pres.each { |pre| Raw.open_element; Raw.configure_open_element(pre); Raw.close_element } }
    assert_equal payloads, cmds.map { |c| c[:user_data] }
  end

  def test_nested_precompiled_with_refs_is_kept_alive_by_outer
    outer = S::ElementDeclaration.new(id: S::ElementId.new(Raw.hash_string("inner", 0, 0)),
                                      layout: { sizing: { width: fixed(1), height: fixed(1) } })
    GC.start
    @ctx.layout { Raw.open_element; Raw.configure_open_element(outer); Raw.close_element }
    assert_equal "inner", outer.to_h[:id][:string_id]
  end

  def test_merge_overlays_fields
    base = S::ElementDeclaration.new(layout: { padding: 2, child_gap: 3 }, background_color: [1, 2, 3, 255])
    merged = base.merge(layout: { child_gap: 9 }, corner_radius: 4)
    h = merged.to_h
    assert_equal 2, h[:layout][:padding][:left]
    assert_equal 9, h[:layout][:child_gap]
    assert_equal 4.0, h[:corner_radius][:top_left]
    assert_equal 3, base.to_h[:layout][:child_gap], "base is unchanged"
  end

  def test_configure_open_element_with_overlay
    base = S::ElementDeclaration.new(layout: { sizing: { width: fixed(5), height: fixed(5) } },
                                     background_color: [1, 2, 3, 255])
    cmds = @ctx.layout do
      Raw.open_element
      Raw.configure_open_element_with(base, background_color: [9, 9, 9, 255], layout: { sizing: { height: fixed(1) } })
      Raw.close_element
    end
    rect = cmds.first
    assert_equal [0.0, 0.0, 5.0, 1.0], box(rect)
    assert_equal 9.0, rect[:render_data][:rectangle][:background_color][:r]
  end

  def test_open_text_element_with_base_and_overrides
    base = S::TextElementConfig.new(font_size: 12, text_color: [1, 1, 1, 255])
    cmds = @ctx.layout { Raw.open_text_element("hi", base, font_id: 3) }
    text = cmds.first[:render_data][:text]
    assert_equal [12, 3, 1.0], [text[:font_size], text[:font_id], text[:text_color][:r]]
  end

  def test_uninitialized_struct_raises_instead_of_crashing
    err = assert_raises(TypeError) { S::Color.allocate.to_h }
    assert_match(/uninitialized Clayrb::Core::Structs::Color/, err.message)
    assert_raises(TypeError) { S::Color.allocate.merge(r: 1) }
    assert_raises(TypeError) { S::Color.allocate.dup }
  end

  def test_abstract_struct
    assert_raises(TypeError) { Clayrb::Core::Struct.new }
    assert_raises(TypeError) { Clayrb::Core::Struct.allocate.to_h }
    assert_raises(TypeError) { Clayrb::Core::Struct.allocate.merge({}) }
    assert_raises(TypeError) { @ctx.layout { element(background_color: Clayrb::Core::Struct.allocate) } }
  end

  def test_uninitialized_struct_passed_to_converters_raises
    err = assert_raises(TypeError) do
      @ctx.layout { Raw.open_element; Raw.configure_open_element(S::ElementDeclaration.allocate) }
    end
    assert_match(/uninitialized/, err.message)
    err = assert_raises(TypeError) { @ctx.layout { element(background_color: S::Color.allocate) } }
    assert_match(/uninitialized Clayrb::Core::Structs::Color/, err.message)
    assert_raises(TypeError) { S::ElementDeclaration.new(background_color: S::Color.allocate) }
    # the context is still usable afterward
    assert_equal 1, @ctx.layout { element(layout: { sizing: { width: fixed(1), height: fixed(1) } },
                                          background_color: [1, 1, 1, 255]) }.to_a.size
  end

  def test_dup_and_clone_are_independent_and_gc_safe
    payload = +"payload"
    src = S::ElementDeclaration.new(id: Raw.hash_string("copied", 0, 0),
                                    layout: { sizing: { width: fixed(1), height: fixed(1) } },
                                    background_color: [1, 2, 3, 255], user_data: payload)
    copies = [src.dup, src.clone, S::Color.new([1, 2, 3]).dup, S::Color.new([1, 2, 3]).clone]
    expected = src.to_h
    src = nil # rubocop:disable Lint/UselessAssignment
    GC.start
    assert copies.all?(&:frozen?)
    assert_equal expected, copies[0].to_h
    assert_equal expected, copies[1].to_h
    assert_equal({ r: 1.0, g: 2.0, b: 3.0, a: 0.0 }, copies[2].to_h)
    assert_equal({ r: 1.0, g: 2.0, b: 3.0, a: 0.0 }, copies[3].to_h)
    cmds = @ctx.layout { Raw.open_element; Raw.configure_open_element(copies[0]); Raw.close_element }
    assert_same payload, cmds.first[:user_data]
    assert_raises(FrozenError) { copies[2].send(:initialize_copy, S::Color.new) }
    copies = nil # rubocop:disable Lint/UselessAssignment
    GC.start
  end

  def test_structs_can_be_built_without_a_context
    out = `#{RbConfig.ruby} -I#{File.expand_path('../lib', __dir__)} -rclayrb/core -e '
      s = Clayrb::Core::Structs::ElementId.new(id: 1, string_id: "no ctx")
      print s.to_h[:string_id]'`
    assert_equal "no ctx", out
  end
end
