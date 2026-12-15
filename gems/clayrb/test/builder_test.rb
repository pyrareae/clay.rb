# frozen_string_literal: true

require "test_helper"

class BuilderTest < Minitest::Test
  include UITestHelpers

  def setup
    @ui = new_ui
  end

  def test_row_layout
    cmds = @ui.layout do |c|
      c.box(:root, width: :grow, height: :grow, direction: :row, gap: 2, padding: 1, bg: :black) do
        c.box(:a, width: 10, height: :grow, bg: :red)
        c.box(:b, width: :grow, height: 3, bg: :blue) { c.text "hi" }
      end
    end
    assert_equal [[:rectangle, 0, 0, 40, 10], [:rectangle, 1, 1, 10, 8],
                  [:rectangle, 13, 1, 26, 3], [:text, 13, 1, 2, 1]], rects(cmds)
  end

  def test_ids_and_bounds
    @ui.layout do |c|
      c.box(:root, width: :grow, direction: :column) do
        3.times { |i| c.box([:row, i], height: 2, width: :grow) }
      end
    end
    assert_equal({ x: 0.0, y: 4.0, width: 40.0, height: 2.0 }, @ui.bounds([:row, 2]))
    assert_equal @ui.bounds(:root), @ui.bounds("root")
    assert_nil @ui.bounds(:missing)
  end

  def test_element_ids_are_cached_precompiled_structs
    id = @ui.element_id(:thing)
    assert_kind_of Clayrb::Core::Structs::ElementId, id
    assert_same id, @ui.element_id(:thing)
    assert_equal "thing", id.to_h[:string_id]
    assert_equal Clayrb::Core::Raw.hash_string("row", 2, 0)[:id], @ui.element_id([:row, 2]).to_h[:id]
  end

  def test_style_overrides_merge_nested_fields
    style = Clayrb::Style.new(width: 10, height: 4, padding: 1, bg: :gray)
    cmds = @ui.layout { |c| c.box(:o, style, height: 2) { c.text "x" } } # height overrides, width kept
    assert_equal [[:rectangle, 0, 0, 10, 2], [:text, 1, 1, 1, 1]], rects(cmds)
  end

  # Issue: an override changing a sizing axis's type kept the style's size
  # (grow clamped to the fixed 10), because axes were merged field by field.
  def test_style_fixed_width_overridden_by_grow
    style = Clayrb::Style.new(width: 10, height: 1)
    @ui.layout { |c| c.box(:root, width: :grow, height: :grow) { c.box(:a, style, width: :grow, bg: :red) } }
    assert_equal 40.0, @ui.bounds(:a)[:width]
  end

  def test_style_fixed_width_overridden_by_fit
    style = Clayrb::Style.new(width: 10, height: 1)
    @ui.layout { |c| c.box(:a, style, width: :fit) { c.box(width: 3, height: 1) } }
    assert_equal 3.0, @ui.bounds(:a)[:width]
  end

  def test_percent_and_fixed_override_each_other
    half = Clayrb::Style.new(width: "50%", height: 1)
    fixed = Clayrb::Style.new(width: 7, height: 1)
    @ui.layout do |c|
      c.box(:root, width: :grow, height: :grow, direction: :column) do
        c.box(:p2f, half, width: 6)
        c.box(:f2p, fixed, width: "25%")
        c.box(:f2g, fixed, width: Clayrb::Sizing.grow(max: 20))
      end
    end
    assert_equal 6.0, @ui.bounds(:p2f)[:width]
    assert_equal 10.0, @ui.bounds(:f2p)[:width]
    assert_equal 20.0, @ui.bounds(:f2g)[:width]
  end

  def test_raw_sizing_hash_override_replaces_the_axis
    style = Clayrb::Style.new(width: 10, height: 1)
    @ui.layout { |c| c.box(:root, width: :grow, height: :grow) { c.box(:a, style, width: { type: :grow }) } }
    assert_equal 40.0, @ui.bounds(:a)[:width]
  end

  def test_styles_with_overrides
    card = Clayrb::Style.new(padding: 2, bg: :gray, width: 10, height: 4)
    cmds = @ui.layout do |c|
      c.box(:x, card, bg: :red)
      c.box(card) # style without id
    end
    assert_equal [[:rectangle, 0, 0, 10, 4], [:rectangle, 10, 0, 10, 4]], rects(cmds)
    assert_equal({ r: 220.0, g: 50.0, b: 47.0, a: 255.0 }, cmds.first[:render_data][:rectangle][:background_color])
  end

  def test_yielded_style_keeps_self_in_nested_blocks
    helper_called = false
    define_singleton_method(:helper) { helper_called = true }
    @ui.layout do |c|
      c.box(:root) do # zero-arity nested block: must NOT be instance_exec'd
        helper
        c.text "x"
      end
    end
    assert helper_called
  end

  def test_instance_exec_style
    cmds = @ui.layout do
      box(:root, width: grow, height: fixed(3), bg: :white) { text "terse" }
    end
    assert_equal [[:rectangle, 0, 0, 40, 3], [:text, 0, 0, 5, 1]], rects(cmds)
  end

  def test_text_styles
    title = Clayrb::Style.text(color: :white, size: 24)
    cmds = @ui.layout { |c| c.text "T", title, color: :red }
    text = cmds.first[:render_data][:text]
    assert_equal 24, text[:font_size]
    assert_equal 220.0, text[:text_color][:r]
  end

  # Issue: a Hash text style raised NoMethodError (only TextStyle worked).
  def test_text_accepts_a_hash_style
    cmds = @ui.layout { |c| c.text "T", { color: :red, size: 24 }, color: :blue }
    text = cmds.first[:render_data][:text]
    assert_equal 24, text[:font_size]
    assert_equal 38.0, text[:text_color][:r], "overrides win over the Hash style"
  end

  def test_text_rejects_other_styles
    err = assert_raises(ArgumentError) { @ui.layout { |c| c.text "T", Clayrb::Style.new(bg: :red) } }
    assert_match(/TextStyle, Hash or theme style name, got Clayrb::Style/, err.message)
  end

  def border_width(cmds)
    cmds.find { |c| c[:command_type] == :border }[:render_data][:border][:width]
  end

  def border_color(cmds)
    cmds.find { |c| c[:command_type] == :border }[:render_data][:border][:color]
  end

  # Issue: overriding only the border color reset its width to 1.
  def test_border_color_override_keeps_the_style_width
    thick = Clayrb::Style.new(width: 10, height: 5, border: { color: :white, width: 3 })
    cmds = @ui.layout { |c| c.box(:a, thick, border: { color: :red }) }
    assert_equal 3, border_width(cmds)[:left]
    assert_equal 220.0, border_color(cmds)[:r]
    cmds = @ui.layout { |c| c.box(:a, { width: 10, height: 5, border: { width: 3 } }, border: { color: :red }) }
    assert_equal 3, border_width(cmds)[:top], "Hash style too"
  end

  def test_border_width_override_keeps_the_style_color
    red = Clayrb::Style.new(width: 10, height: 5, border: { color: :red })
    cmds = @ui.layout { |c| c.box(:a, red, border: { width: 2 }) }
    assert_equal 2, border_width(cmds)[:left]
    assert_equal 220.0, border_color(cmds)[:r]
  end

  def test_hover_border_color_keeps_the_width
    [proc { |c| c.box(:a, width: 10, height: 5, border: { width: 3 }, hover: { border: { color: :red } }) },
     proc { |c| c.box(:a, Clayrb::Style.new(width: 10, height: 5, border: { width: 3 }), hover: { border: { color: :red } }) }]
      .each do |frame|
        ui = new_ui
        ui.layout(&frame)
        ui.pointer(1, 1)
        cmds = ui.layout(&frame)
        assert_equal 3, border_width(cmds)[:left]
        assert_equal 220.0, border_color(cmds)[:r]
      end
  end

  def test_border_introduced_by_an_override_defaults_to_width_1
    plain = Clayrb::Style.new(width: 10, height: 5)
    cmds = @ui.layout { |c| c.box(:a, plain, border: { color: :red }) }
    assert_equal 1, border_width(cmds)[:left]
    cmds = @ui.layout { |c| c.box(:a, width: 10, height: 5, border: { color: :red }) }
    assert_equal 1, border_width(cmds)[:left], "no style"
    frame = proc { |c| c.box(:a, plain, hover: { border: { between: 2 } }) }
    @ui.layout(&frame)
    @ui.pointer(1, 1)
    cmds = @ui.layout(&frame)
    assert_equal 1, border_width(cmds)[:left], "introduced by hover"
    assert_equal 255.0, border_color(cmds)[:r], "white by default"
  end

  def hovered_cmds(frame)
    ui = new_ui
    ui.layout(&frame)
    ui.pointer(1, 1)
    ui.layout(&frame)
  end

  # Issue: a hover Style was built with standalone defaults, so a partial
  # border reset the base's width to 1.
  def test_hover_style_with_a_partial_border_keeps_the_base_width
    hot = Clayrb::Style.new(border: { color: :red })
    [proc { |c| c.box(:a, width: 10, height: 5, border: { width: 3 }, hover: hot) },
     proc { |c| c.box(:a, Clayrb::Style.new(width: 10, height: 5, border: { width: 3 }), hover: hot) }]
      .each do |frame|
        cmds = hovered_cmds(frame)
        assert_equal 3, border_width(cmds)[:left]
        assert_equal 220.0, border_color(cmds)[:r]
      end
  end

  def test_hover_style_introducing_a_border_defaults_to_width_1
    cmds = hovered_cmds(proc { |c| c.box(:a, width: 10, height: 5, hover: Clayrb::Style.new(border: { color: :red })) })
    assert_equal 1, border_width(cmds)[:left]
    assert_equal 220.0, border_color(cmds)[:r]
  end

  def test_hover_rejects_a_text_style
    frame = proc { |c| c.box(:a, width: 10, height: 5, hover: Clayrb::Style.text(color: :red)) }
    assert_raises(ArgumentError) { hovered_cmds(frame) }
  end

  def test_merged_style_with_partial_border_keeps_the_width
    card = Clayrb::Style.new(width: 10, height: 5, border: { color: :white, width: 3 })
    cmds = @ui.layout { |c| c.box(:a, card + { border: { color: :red } }) }
    assert_equal 3, border_width(cmds)[:left]
    assert_equal 220.0, border_color(cmds)[:r]
  end

  # Issue: UI and Builder each kept their own id cache.
  def test_ui_and_builder_share_one_id_cache
    builder = nil
    @ui.layout { |c| builder = c }
    assert_same @ui.element_id(:x), builder.element_id(:x)
  end

  class Badge < Clayrb::Component
    def initialize(label:) = @label = label
    def render(c, &children)
      c.box(padding: 1, bg: :blue) do
        c.text @label
        children&.call(c)
      end
    end
  end

  def test_components
    cmds = @ui.layout do |c|
      c.render Badge, label: "new"
      c.render(Badge.new(label: "kid")) { c.text "child" }
    end
    texts = cmds.select { |x| x[:command_type] == :text }.map { |x| x[:render_data][:text][:string_contents] }
    assert_equal %w[new kid child], texts
    assert_raises(NotImplementedError) { @ui.layout { |c| c.render Clayrb::Component } }
  end

  def test_exception_inside_block_leaves_ui_usable
    assert_raises(ZeroDivisionError) do
      @ui.layout { |c| c.box(:a) { c.box(:b) { 1 / 0 } } }
    end
    cmds = @ui.layout { |c| c.box(:a, width: 1, height: 1, bg: :red) }
    assert_equal 1, cmds.size
  end

  def test_scroll_container
    content = proc do |c|
      c.box(:list, width: 10, height: 3, direction: :column, scroll: :vertical) do
        10.times { |i| c.text "row #{i}" }
      end
    end
    @ui.layout(&content)
    @ui.pointer(1, 1)
    @ui.scroll(0, -1, dt: 0.016)
    cmds = @ui.layout(&content)
    first_text = cmds.find { |x| x[:command_type] == :text }
    assert_operator first_text[:bounding_box][:y], :<, 0, "content should be scrolled up"
    assert_equal :scissor_start, cmds.first[:command_type]
  end

  # Issue (file browser): no DSL way to set or read a scroll position.
  def test_scroll_to_and_scroll_position
    content = proc do |c|
      c.box(:list, width: 10, height: 3, direction: :column, scroll: :vertical) do
        10.times { |i| c.text "row #{i}" }
      end
    end
    @ui.layout(&content)
    assert @ui.scroll_to(:list, y: -2)
    assert_equal({ x: 0.0, y: -2.0 }, @ui.scroll_position(:list))
    cmds = @ui.layout(&content)
    row2 = cmds.find { |x| x[:command_type] == :text && x[:render_data][:text][:string_contents] == "row 2" }
    assert_equal 0.0, row2[:bounding_box][:y]
    assert_nil @ui.scroll_position(:missing)
    refute @ui.scroll_to(:missing, y: 0)
  end

  # Issue: mid-layout, clay's scroll container lookup reads the half-built
  # frame (spurious nil, or another element's data), so it raises there;
  # bounds and pointer_over? keep reporting the previous frame.
  def test_scroll_position_is_outside_layout_but_bounds_work_inside
    content = proc do |c|
      c.box(:list, width: 10, height: 3, direction: :column, scroll: :vertical) do
        10.times { |i| c.text "row #{i}" }
      end
    end
    @ui.layout(&content)
    @ui.pointer(1, 1)
    seen = nil
    assert_raises(Clayrb::Core::LayoutStateError) { @ui.layout { |_c| @ui.scroll_position(:list) } }
    assert_raises(Clayrb::Core::LayoutStateError) { @ui.layout { |_c| @ui.scroll_to(:list, y: 0) } }
    @ui.layout(&content)
    @ui.layout do |c|
      seen = [@ui.bounds(:list), @ui.pointer_over?(:list)]
      content.call(c)
    end
    assert_equal [{ x: 0.0, y: 0.0, width: 10.0, height: 3.0 }, true], seen
    assert_equal({ x: 0.0, y: 0.0 }, @ui.scroll_position(:list))
  end

  # Issue (file browser): hovered? runs inside the block, after the element
  # is configured, so it couldn't change the element's own style.
  def test_hover_option_styles_the_element_itself
    frame = proc { |c| c.box(:btn, width: 5, height: 2, bg: :gray, hover: { bg: :red }) }
    @ui.layout(&frame)
    @ui.pointer(1, 1)
    hovered = @ui.layout(&frame).first[:render_data][:rectangle][:background_color]
    @ui.pointer(30, 8)
    @ui.layout(&frame) # hover is hit-tested against the previous frame
    plain = @ui.layout(&frame).first[:render_data][:rectangle][:background_color]
    assert_equal 220.0, hovered[:r], "red while hovered"
    assert_equal 128.0, plain[:r], "gray otherwise"
  end

  def test_hover_can_change_the_sizing_type
    [{ width: 10, height: 1 }, Clayrb::Style.new(width: 10, height: 1)].each do |base|
      ui = new_ui
      frame = proc do |c|
        c.box(:root, width: :grow, height: :grow) do
          base.is_a?(Hash) ? c.box(:a, **base, hover: { width: :grow }) : c.box(:a, base, hover: { width: :grow })
        end
      end
      ui.layout(&frame)
      assert_equal 10.0, ui.bounds(:a)[:width]
      ui.pointer(1, 0)
      ui.layout(&frame)
      assert_equal 40.0, ui.bounds(:a)[:width], "grows while hovered (#{base.class})"
    end
  end

  def test_hover_switches_between_percent_and_fixed
    frame = proc do |c|
      c.box(:root, width: :grow, height: :grow, direction: :column) do
        c.box(:p2f, width: "50%", height: 1, hover: { width: 6 })
        c.box(:f2p, width: 7, height: 1, hover: { width: "25%" })
      end
    end
    @ui.layout(&frame)
    @ui.pointer(1, 0)
    @ui.layout(&frame)
    assert_equal 6.0, @ui.bounds(:p2f)[:width], "percent -> fixed"
    @ui.pointer(1, 1)
    @ui.layout(&frame)
    assert_equal 10.0, @ui.bounds(:f2p)[:width], "fixed -> percent"
  end

  def test_hover_option_accepts_a_style_and_needs_an_id
    hot = Clayrb::Style.new(bg: :red)
    @ui.layout { |c| c.box(:a, width: 2, height: 2, hover: hot) }
    assert_raises(ArgumentError) { @ui.layout { |c| c.box(width: 2, hover: { bg: :red }) } }
  end

  # Issue (file browser): indexed ids had to be [name, Integer];
  # [:header, :name] raised a TypeError from Integer().
  def test_composite_ids
    ids = [[:header, :name], [:header, :size], [:cell, 3, :name], [:row, 2]].map { |id| @ui.element_id(id).to_h[:id] }
    assert_equal ids.uniq, ids, "all distinct"
    assert_equal Clayrb::Core::Raw.hash_string("row", 2, 0)[:id], ids.last, "[name, Integer] is still CLAY_IDI"
    cmds = @ui.layout { |c| c.box([:header, :name], width: 3, height: 1, bg: :red) }
    assert_equal 1, cmds.size
  end

  # Issue: floating: { parent: :sidebar } raised a TypeError - only Integer
  # and { id: } parents worked, not the ids box() takes.
  def test_floating_parent_accepts_any_element_id
    tip = { width: 3, height: 1, floating: { to: :element, offset: [1, 1] } }
    parents = {
      sym: :sidebar, str: "sidebar", idx: [:row, 2], struct: @ui.element_id(:sidebar),
      int: @ui.element_id(:sidebar).to_h[:id], hash: { id: @ui.element_id([:row, 2]).to_h[:id] }
    }
    @ui.layout do |c|
      c.box(:root, width: :grow, height: :grow, direction: :row) do
        c.box(:sidebar, width: 10, height: :grow)
        c.box(:main, width: :grow, direction: :column) do
          3.times { |i| c.box([:row, i], height: 2, width: :grow) }
        end
        parents.each do |name, parent|
          c.box([:tip, name], **tip, floating: tip[:floating].merge(parent: parent))
        end
        c.box(:styled, { **tip, floating: tip[:floating].merge(parent: :sidebar) })
        c.box(:tip_style, Clayrb::Style.new(**tip, floating: tip[:floating].merge(parent: @ui.element_id([:row, 2]))))
      end
    end
    sidebar = @ui.bounds(:sidebar)
    row = @ui.bounds([:row, 2])
    assert_equal({ x: 10.0, y: 4.0, width: 30.0, height: 2.0 }, row)
    at = ->(b) { [b[:x] + 1, b[:y] + 1] }
    %i[sym str struct int].each { |n| assert_equal at[sidebar], @ui.bounds([:tip, n]).values_at(:x, :y), n.to_s }
    %i[idx hash].each { |n| assert_equal at[row], @ui.bounds([:tip, n]).values_at(:x, :y), n.to_s }
    assert_equal at[sidebar], @ui.bounds(:styled).values_at(:x, :y)
    assert_equal at[row], @ui.bounds(:tip_style).values_at(:x, :y)
  end

  def test_floating_parent_in_hover_overrides
    frame = proc do |c|
      c.box(:root, width: :grow, height: :grow, direction: :row) do
        c.box(:main, width: :grow, height: :grow) do
          c.box(:tip, width: 3, height: 1, hover: { floating: { to: :element, parent: [:row, 0], offset: [2, 3] } })
        end
        c.box([:row, 0], width: 5, height: 2) # declared after its floating child
      end
    end
    @ui.layout(&frame)
    @ui.pointer(*@ui.bounds(:tip).values_at(:x, :y))
    @ui.layout(&frame)
    row = @ui.bounds([:row, 0])
    assert_equal [row[:x] + 2, row[:y] + 3], @ui.bounds(:tip).values_at(:x, :y)
  end

  def test_floating_parent_in_either_order
    [true, false, true].each do |child_first| # first frame, then each order again
      @ui.layout do |c|
        c.box(:root, width: :grow, height: :grow, direction: :column) do
          tip = -> { c.box(:tip, width: 2, height: 1, floating: { to: :element, parent: :sidebar, offset: [1, 1] }) }
          tip.call if child_first
          c.box(:top, width: 4, height: 2)
          c.box(:sidebar, width: 6, height: 3)
          tip.call unless child_first
        end
      end
      assert_equal({ x: 1.0, y: 3.0 }, @ui.bounds(:tip).slice(:x, :y))
    end
  end

  def test_floating_parent_missing_names_the_parent
    frame = proc do |c, sidebar|
      c.box(:tip, width: 2, height: 1, floating: { to: :element, parent: [:side, :bar] })
      c.box([:side, :bar], width: 6, height: 3) if sidebar
    end
    @ui.layout { |c| frame.call(c, true) }
    err = assert_raises(Clayrb::Core::LayoutError) { @ui.layout { |c| frame.call(c, false) } }
    id = @ui.element_id([:side, :bar]).to_h[:id]
    assert_match(/floating element attaches to element id #{id} \(\[:side, :bar\]\), which wasn't declared this frame/,
                 err.message)
    assert_equal [{ type: :floating_container_parent_not_found, parent_id: id, parent_name: [:side, :bar],
                    message: "floating element attaches to element id #{id} ([:side, :bar]), which wasn't declared this frame" }],
                 err.errors
    refute_nil err.render_commands
    @ui.layout { |c| frame.call(c, true) } # still usable
    assert_equal({ x: 0.0, y: 0.0 }, @ui.bounds(:tip).slice(:x, :y))
  end

  def test_hover
    frame = proc do |c|
      c.box(:btn, width: 5, height: 2) { c.text(c.hovered? ? "on" : "off") }
    end
    @ui.layout(&frame)
    @ui.pointer(1, 1)
    cmds = @ui.layout(&frame)
    assert_equal "on", cmds.first[:render_data][:text][:string_contents]
    assert @ui.pointer_over?(:btn)
  end

  def test_measure_text_accepts_object_with_measure_text
    measurer = Object.new
    def measurer.measure_text(t, _) = [t.length * 2, 1]
    ui = Clayrb::UI.new(width: 20, height: 5, measure_text: measurer)
    assert_equal [[:text, 0, 0, 6, 1]], rects(ui.layout { |c| c.text "abc" })
  end

  def test_two_uis_are_independent
    other = new_ui(width: 10, height: 2)
    a = @ui.layout { |c| c.box(width: :grow, height: :grow, bg: :red) }
    b = other.layout { |c| c.box(width: :grow, height: :grow, bg: :red) }
    assert_equal [[:rectangle, 0, 0, 40, 10]], rects(a)
    assert_equal [[:rectangle, 0, 0, 10, 2]], rects(b)
  end

  def test_custom_builder_class
    klass = Class.new(Clayrb::Builder) { def badge(label) = text("[#{label}]") }
    ui = Clayrb::UI.new(width: 20, height: 5, measure_text: UITestHelpers::MONO, builder: klass)
    assert_instance_of klass, ui.builder
    assert_equal "[x]", ui.layout { |c| c.badge "x" }.first[:render_data][:text][:string_contents]
  end

  def test_pointer_over_ids_includes_anonymous_elements
    @ui.layout { |c| c.box(:outer, width: 10, height: 4) { c.box(width: 5, height: 2) } }
    @ui.pointer(8, 3) # outer only (plus clay's root)
    outer_only = @ui.pointer_over_ids.map { _1[:id] }
    @ui.pointer(1, 1) # outer and the anonymous inner box
    ids = @ui.pointer_over_ids.map { _1[:id] }
    assert_includes outer_only, @ui.element_id(:outer).to_h[:id]
    assert_equal outer_only.size + 1, ids.size
  end
end
