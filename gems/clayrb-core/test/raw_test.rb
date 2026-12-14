# frozen_string_literal: true

require "test_helper"

class RawTest < Minitest::Test
  include CoreTestHelpers

  def setup
    @ctx = new_context
  end

  def test_basic_layout_math
    cmds = @ctx.layout do
      element(layout: { sizing: { width: grow, height: grow }, padding: 2, child_gap: 1,
                        layout_direction: :top_to_bottom },
              background_color: [10, 20, 30, 255]) do
        Raw.open_text_element("hello")
        element(layout: { sizing: { width: fixed(5), height: fixed(2) } }, background_color: [255, 0, 0, 255])
      end
    end
    assert_equal %i[rectangle text rectangle], cmds.map { |c| c[:command_type] }
    assert_equal [0.0, 0.0, 40.0, 10.0], box(cmds[0])
    assert_equal [2.0, 2.0, 5.0, 1.0], box(cmds[1])
    assert_equal [2.0, 4.0, 5.0, 2.0], box(cmds[2])
    assert_equal({ r: 10.0, g: 20.0, b: 30.0, a: 255.0 }, cmds[0][:render_data][:rectangle][:background_color])
  end

  def test_struct_shorthands
    cmds = @ctx.layout do
      # padding and radius as a single Numeric, color as an Array
      element(layout: { padding: 1, sizing: { width: fixed(4), height: fixed(4) } },
              background_color: [1, 2, 3, 4], corner_radius: 2)
    end
    rect = cmds.first[:render_data][:rectangle]
    assert_equal({ r: 1.0, g: 2.0, b: 3.0, a: 4.0 }, rect[:background_color])
    assert_equal [2.0] * 4, rect[:corner_radius].values
  end

  def test_short_arrays_leave_remaining_fields_zero
    # Core is 1:1 with C: a 3-element color leaves alpha at 0, and clay emits
    # nothing for a fully transparent background. (The DSL defaults alpha to 255.)
    cmds = @ctx.layout do
      element(layout: { sizing: { width: fixed(4), height: fixed(4) } }, background_color: [1, 2, 3])
    end
    assert_equal 0, cmds.size
  end

  def test_sizing_union_round_trips_through_element_data
    @ctx.layout do
      element(id: Raw.hash_string("pct", 0, 0),
              layout: { sizing: { width: { type: :percent, size: { percent: 0.5 } }, height: fixed(3) } })
    end
    data = Raw.get_element_data(Raw.hash_string("pct", 0, 0))
    assert data[:found]
    assert_equal({ x: 0.0, y: 0.0, width: 20.0, height: 3.0 }, data[:bounding_box])
  end

  def test_hash_string_matches_clay_ids
    id = Raw.hash_string("root", 0, 0)
    assert_equal "root", id[:string_id]
    assert_equal id, Raw.get_element_id("root")
    refute_equal Raw.hash_string("row", 1, 0)[:id], Raw.hash_string("row", 2, 0)[:id]
    assert_equal Raw.hash_string("row", 3, 0)[:id], Raw.get_element_id_with_index("row", 3)[:id]
  end

  def test_user_data_round_trips_any_ruby_object
    payload = Struct.new(:name).new("button")
    cmds = @ctx.layout do
      element(layout: { sizing: { width: fixed(1), height: fixed(1) } }, background_color: [1, 1, 1, 1],
              user_data: payload)
    end
    assert_same payload, cmds.first[:user_data]
  end

  def test_image_and_custom_data_pass_through
    tex = Object.new
    cmds = @ctx.layout do
      element(layout: { sizing: { width: fixed(2), height: fixed(2) } }, image: { image_data: tex })
      element(layout: { sizing: { width: fixed(2), height: fixed(2) } }, custom: { custom_data: :widget })
    end
    image, custom = cmds.to_a
    assert_equal :image, image[:command_type]
    assert_same tex, image[:render_data][:image][:image_data]
    assert_equal :widget, custom[:render_data][:custom][:custom_data]
  end

  def test_clip_produces_scissor_commands
    cmds = @ctx.layout do
      element(layout: { sizing: { width: fixed(5), height: fixed(2) } }, clip: { vertical: true }) do
        Raw.open_text_element("a\nb\nc")
      end
    end
    types = cmds.map { |c| c[:command_type] }
    assert_equal :scissor_start, types.first
    assert_equal :scissor_end, types.last
    assert_equal({ clip: { horizontal: false, vertical: true } }, cmds.first[:render_data])
  end

  def test_floating_elements_get_z_index
    cmds = @ctx.layout do
      element(layout: { sizing: { width: grow, height: grow } }) do
        element(layout: { sizing: { width: fixed(3), height: fixed(3) } }, background_color: [9, 9, 9, 255],
                floating: { attach_to: :parent, offset: [4, 5], z_index: 7 })
      end
    end
    float = cmds.find { |c| c[:z_index] == 7 }
    assert_equal [4.0, 5.0, 3.0, 3.0], box(float)
  end

  # --- validation -----------------------------------------------------------

  def test_unknown_keys_are_rejected_with_suggestions
    err = assert_raises(ArgumentError) { @ctx.layout { element(layuot: {}) } }
    assert_match(/unknown key\(s\) \[:layuot\]/, err.message)
    assert_match(/valid: id,layout,/, err.message)
  end

  def test_bad_enum_values_are_rejected
    err = assert_raises(ArgumentError) { @ctx.layout { element(layout: { layout_direction: :diagonal }) } }
    assert_match(/LayoutDirection: invalid value :diagonal/, err.message)
  end

  def test_integer_ranges_are_checked
    assert_raises(RangeError) { @ctx.layout { element(layout: { padding: -1 }) } }
    assert_raises(RangeError) { @ctx.layout { element(layout: { child_gap: 70_000 }) } }
  end

  def test_type_errors
    assert_raises(TypeError) { @ctx.layout { element(layout: "big") } }
    err = assert_raises(ArgumentError) { @ctx.layout { element(background_color: [1, 2, 3, 4, 5]) } }
    assert_match(/at most 4 values/, err.message)
  end

  # --- layout state guards --------------------------------------------------

  def test_element_functions_require_a_layout
    assert_raises(Clayrb::Core::LayoutStateError) { Raw.open_element }
    assert_raises(Clayrb::Core::LayoutStateError) { Raw.open_text_element("x") }
    assert_raises(Clayrb::Core::LayoutStateError) { Raw.end_layout }
  end

  OUTSIDE_LAYOUT_CALLS = {
    set_pointer_state: -> { Raw.set_pointer_state([1, 1], false) },
    update_scroll_containers: -> { Raw.update_scroll_containers(false, [0, -1], 0.016) },
    reset_measure_text_cache: -> { Raw.reset_measure_text_cache },
    set_layout_dimensions: -> { Raw.set_layout_dimensions([40, 12]) },
    set_scroll_position: -> { Raw.set_scroll_position(Raw.hash_string("list", 0, 0), [0, 0]) },
    get_scroll_container_data: -> { Raw.get_scroll_container_data(Raw.hash_string("list", 0, 0)) }
  }.freeze

  def test_input_and_setup_functions_raise_inside_a_layout
    list = proc do
      element(id: Raw.hash_string("list", 0, 0),
              layout: { sizing: { width: fixed(10), height: fixed(3) } },
              clip: { vertical: true, child_offset: Raw.get_scroll_offset }) do
        Raw.open_text_element("row")
      end
    end
    @ctx.layout(&list)
    OUTSIDE_LAYOUT_CALLS.each do |name, call|
      err = assert_raises(Clayrb::Core::LayoutStateError, name.to_s) do
        @ctx.layout do
          list.call
          call.call
        end
      end
      assert_match(/only valid outside a layout/, err.message)
      refute @ctx.in_layout?
      # Still fine outside a layout: before begin_layout and after end_layout.
      call.call
      @ctx.layout(&list)
      call.call
    end
  end

  # Issue: mid-layout, scroll entries for containers not yet re-declared this
  # frame point at reused slots of the half-built element array, so
  # get_scroll_container_data said found: false for an existing container, or
  # returned another element's clip config. The hash-map and pointer queries
  # only read persistent state and keep giving the previous frame's results.
  def test_read_only_queries_inside_a_layout_see_the_previous_frame
    id = Raw.hash_string("list", 0, 0)
    list = proc do
      element(id: id, layout: { sizing: { width: fixed(10), height: fixed(3) } },
              clip: { vertical: true, child_offset: Raw.get_scroll_offset }) do
        Raw.open_text_element("row")
      end
    end
    @ctx.layout(&list)
    Raw.set_pointer_state([1, 1], false)
    seen = nil
    @ctx.layout do
      # Takes the slot the list had last frame, with a different clip config.
      element(layout: { sizing: { width: fixed(2), height: fixed(2) } }, clip: { horizontal: true })
      seen = { bounds: Raw.get_element_data(id), over: Raw.pointer_over(id),
               over_ids: Raw.get_pointer_over_ids.map { |e| e[:id] } }
      list.call
    end
    assert_equal({ bounding_box: { x: 0.0, y: 0.0, width: 10.0, height: 3.0 }, found: true }, seen[:bounds])
    assert seen[:over]
    assert_includes seen[:over_ids], id[:id]
    data = Raw.get_scroll_container_data(id)
    assert data[:found]
    assert data[:config][:vertical]
    refute data[:config][:horizontal]
  end

  def test_resetting_the_measure_cache_from_the_measure_callback_raises
    calls = 0
    @ctx.measure_text = lambda do |text, _config|
      calls += 1
      Raw.reset_measure_text_cache if calls == 1
      [text.length, 1]
    end
    err = assert_raises(Clayrb::Core::LayoutStateError) { @ctx.layout { Raw.open_text_element("a b") } }
    assert_match(/only valid outside a layout/, err.message)
  end

  def test_unbalanced_close_raises
    assert_raises(Clayrb::Core::LayoutStateError) { @ctx.layout { Raw.close_element } }
  end

  def test_unclosed_elements_are_closed_and_reported
    err = assert_raises(Clayrb::Core::LayoutStateError) do
      Raw.begin_layout
      Raw.open_element
      Raw.open_element
      Raw.end_layout
    end
    assert_match(/2 element\(s\) were still open/, err.message)
    refute @ctx.in_layout?
  end

  def test_unconfigured_elements_are_safe
    # open without configure (or configure aborted by a conversion error)
    # must not crash clay
    cmds = @ctx.layout do
      Raw.open_element
      Raw.open_text_element("x")
      Raw.close_element
    end
    assert_equal 1, cmds.size
  end

  def test_double_configure_raises
    assert_raises(Clayrb::Core::LayoutStateError) do
      @ctx.layout { Raw.open_element; Raw.configure_open_element({}); Raw.configure_open_element({}) }
    end
  end

  def test_begin_twice_raises
    Raw.begin_layout
    assert_raises(Clayrb::Core::LayoutStateError) { Raw.begin_layout }
  ensure
    Raw.end_layout
  end

  def test_functions_raise_without_context
    # Run in a subprocess so no context has ever been created.
    out = `#{RbConfig.ruby} -I#{File.expand_path('../lib', __dir__)} -rclayrb/core -e '
      begin; Clayrb::Core::Raw.begin_layout; rescue Clayrb::Core::NoContextError => e; print e.class; end'`
    assert_equal "Clayrb::Core::NoContextError", out
  end

  # --- clay errors ----------------------------------------------------------

  def test_clay_errors_raise_layout_error_with_details
    err = assert_raises(Clayrb::Core::LayoutError) do
      @ctx.layout do
        element(id: Raw.hash_string("dup", 0, 0))
        element(id: Raw.hash_string("dup", 0, 0))
      end
    end
    assert_equal :duplicate_id, err.errors.first[:type]
    assert_kind_of Clayrb::Core::RenderCommands, err.render_commands
  end

  def test_clay_errors_can_be_collected_instead
    @ctx.raise_errors = false
    @ctx.layout { element(layout: { sizing: { width: { type: :percent, size: { percent: 2.0 } } } }) }
    assert_equal [:percentage_over_1], @ctx.errors.map { |e| e[:type] }
  ensure
    @ctx.raise_errors = true
  end

  # --- render commands -------------------------------------------------------

  def test_render_commands_are_enumerable_and_indexable
    cmds = @ctx.layout { 3.times { |i| Raw.open_text_element("t#{i}") } }
    assert_equal 3, cmds.size
    assert_equal "t2", cmds[-1][:render_data][:text][:string_contents]
    assert_nil cmds[3]
    assert_equal 3, cmds.each.size
    assert_equal %w[t0 t1 t2], cmds.map { |c| c[:render_data][:text][:string_contents] }
  end

  def test_render_commands_go_stale_on_next_frame
    cmds = @ctx.layout { Raw.open_text_element("old") }
    assert cmds.valid?
    @ctx.layout {}
    refute cmds.valid?
    assert_raises(Clayrb::Core::StaleRenderCommandsError) { cmds.first }
    assert_match(/stale/, cmds.inspect)
  end

  def test_render_commands_from_another_context_stay_valid
    a_cmds = @ctx.layout { Raw.open_text_element("from a") }
    other = new_context
    other.layout { Raw.open_text_element("from b") }
    assert_equal "from a", a_cmds.first[:render_data][:text][:string_contents]
  end

  # --- interaction ------------------------------------------------------------

  def test_hovered_and_on_hover
    frame = lambda do |hits|
      @ctx.layout do
        element(id: Raw.hash_string("target", 0, 0), layout: { sizing: { width: fixed(10), height: fixed(5) } }) do
          hits << :hovered if Raw.hovered
          Raw.on_hover { |id, pointer| hits << [id[:string_id], pointer[:state]] }
        end
      end
    end
    hits = []
    frame.call(hits)
    Raw.set_pointer_state([2, 2], true) # fires on_hover from the previous frame
    frame.call(hits)
    assert_includes hits, ["target", :pressed_this_frame]
    assert_includes hits, :hovered
    assert Raw.pointer_over(Raw.hash_string("target", 0, 0))
    # clay's implicit root container is always under the pointer too
    assert_equal %w[Clay__RootContainer target], Raw.get_pointer_over_ids.map { |id| id[:string_id] }
  end

  def test_exception_in_hover_callback_surfaces_from_set_pointer_state
    @ctx.layout do
      element(layout: { sizing: { width: fixed(10), height: fixed(5) } }) { Raw.on_hover { raise "hover boom" } }
    end
    err = assert_raises(RuntimeError) { Raw.set_pointer_state([1, 1], false) }
    assert_equal "hover boom", err.message
  end

  def test_scroll_container_offset
    content = proc do
      element(id: Raw.hash_string("list", 0, 0),
              layout: { sizing: { width: fixed(10), height: fixed(3) }, layout_direction: :top_to_bottom },
              clip: { vertical: true, child_offset: Raw.get_scroll_offset }) do
        10.times { |i| Raw.open_text_element("row #{i}") }
      end
    end
    @ctx.layout(&content)
    Raw.set_pointer_state([1, 1], false)
    Raw.update_scroll_containers(false, [0, -2], 0.016)
    @ctx.layout(&content)
    data = Raw.get_scroll_container_data(Raw.hash_string("list", 0, 0))
    assert data[:found]
    # clay scales wheel deltas and clamps to (content - viewport) = 10 - 3 rows
    assert_equal({ x: 0.0, y: -7.0 }, data[:scroll_position])
    assert_equal({ width: 10.0, height: 3.0 }, data[:scroll_container_dimensions])
  end
end
