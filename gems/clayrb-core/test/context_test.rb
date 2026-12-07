# frozen_string_literal: true

require "test_helper"

class ContextTest < Minitest::Test
  include CoreTestHelpers

  def test_new_context_becomes_current
    a = new_context
    assert a.current?
    b = new_context
    assert b.current?
    refute a.current?
    a.make_current
    assert_same a, Clayrb::Core::Context.current
  end

  def test_capacity_options_change_arena_size
    small = new_context(max_element_count: 256)
    big = new_context(max_element_count: 16_384)
    assert_operator small.memory_size, :<, big.memory_size
  end

  def test_clay_version_constant
    assert_match(/\A\d+\.\d+/, Clayrb::Core::CLAY_VERSION)
  end

  def test_enum_modules
    assert_equal 1, Clayrb::Core::LayoutDirection::TOP_TO_BOTTOM
    assert_equal({ left_to_right: 0, top_to_bottom: 1 }, Clayrb::Core::LayoutDirection::VALUES)
    assert Clayrb::Core::RenderCommandType::VALUES.key?(:scissor_start)
  end

  def test_measure_text_receives_text_and_config
    seen = []
    ctx = new_context(measure_text: ->(t, c) { seen << [t, c[:font_size], c[:font_id]] ; [t.length, 1] })
    ctx.layout { Raw.open_text_element("hi there", font_size: 16, font_id: 2) }
    assert_includes seen, ["hi", 16, 2]
    assert_includes seen, ["there", 16, 2]
  end

  def test_measure_text_may_return_hash
    ctx = new_context(measure_text: ->(t, _) { { width: t.length * 2, height: 3 } })
    cmds = ctx.layout { Raw.open_text_element("abc") }
    assert_equal [0.0, 0.0, 6.0, 3.0], box(cmds.first)
  end

  def test_exception_in_measure_text_propagates_unchanged
    ctx = new_context(measure_text: ->(*) { raise IOError, "font missing" })
    err = assert_raises(IOError) { ctx.layout { Raw.open_text_element("x") } }
    assert_equal "font missing", err.message
    refute ctx.in_layout?, "context should be usable after the error"
    ctx.measure_text = MONO
    assert_equal 1, ctx.layout { Raw.open_text_element("ok") }.size
  end

  def test_gc_stress_during_layout
    ctx = new_context
    GC.stress = true
    cmds = ctx.layout do
      element(layout: { sizing: { width: grow } }, background_color: [1, 2, 3], user_data: Object.new) do
        Raw.open_text_element("survives gc " * 3)
      end
    end
    texts = cmds.select { |c| c[:command_type] == :text }.map { |c| c[:render_data][:text][:string_contents] }
    assert_equal "survives gc survives gc survives gc", texts.join(" ").squeeze(" ").strip
  ensure
    GC.stress = false
  end
end
