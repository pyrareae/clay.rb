# frozen_string_literal: true

require "test_helper"

# Bugs found by the file browser example (examples/file_browser). Each test
# reproduces the reported behaviour.
class RegressionTest < Minitest::Test
  include CoreTestHelpers

  def setup
    @ctx = new_context
  end

  def target_frame(filler: "")
    @ctx.layout do
      # Copied into this frame's string memory first, so it lands where the
      # previous frame put "target" - reusing that memory is what corrupted ids.
      Raw.open_text_element(filler) unless filler.empty?
      element(id: Raw.hash_string("target", 0, 0), layout: { sizing: { width: fixed(10), height: fixed(5) } })
    end
  end

  # Issue: get_pointer_over_ids returned ids whose string_id pointed at the
  # previous frame's (already reused) string memory, e.g. "ow 0" / "owr".
  def test_pointer_over_ids_keep_their_string_ids_across_frames
    target_frame
    Raw.set_pointer_state([2, 2], false) # hit-tested against the frame above
    target_frame(filler: "zzzzzzzzzzzzzzzzzzzzzzzz")
    assert_equal %w[Clay__RootContainer target], Raw.get_pointer_over_ids.map { |id| id[:string_id] }
  end

  def clip_box(name, i = 0)
    element(id: Raw.hash_string(name, i, 0), layout: { sizing: { width: fixed(4), height: fixed(1) } },
            clip: { horizontal: true }) { Raw.open_text_element("clipped text") }
  end

  # Issue: clay v0.14 only has room for 10 clip/scroll elements per frame;
  # the 11th raised "internal_error: ... out of bounds array access".
  def test_more_than_ten_clip_elements_in_one_frame
    @ctx = new_context(width: 200) # wide enough that none are culled
    cmds = @ctx.layout { 25.times { |i| clip_box("cell", i) } }
    assert_equal 25, cmds.count { |c| c[:command_type] == :scissor_start }
  end

  # Issue: stale clip entries were only freed by update_scroll_containers, so
  # apps that never feed scroll input ran out after a few frames of changing ids.
  def test_clip_elements_with_changing_ids_without_scroll_updates
    20.times do |frame|
      @ctx.layout { 3.times { |i| clip_box("frame#{frame}", i) } }
    end
    assert_empty @ctx.errors
  end

  # Issue: no way to set a scroll container's position (e.g. to keep a
  # selection in view or reset scroll), only to read a copy of it.
  def test_set_scroll_position
    list = Raw.hash_string("list", 0, 0)
    content = proc do
      Raw.open_element # get_scroll_offset reads the *open* element, so open first
      Raw.configure_open_element(id: list, layout: { sizing: { width: fixed(10), height: fixed(3) },
                                                     layout_direction: :top_to_bottom },
                                 clip: { vertical: true, child_offset: Raw.get_scroll_offset })
      10.times { |i| Raw.open_text_element("row #{i}") }
      Raw.close_element
    end
    @ctx.layout(&content)
    assert_equal true, Raw.set_scroll_position(list, [0, -4])
    assert_equal({ x: 0.0, y: -4.0 }, Raw.get_scroll_container_data(list)[:scroll_position])
    cmds = @ctx.layout(&content)
    row4 = cmds.find { |c| c[:command_type] == :text && c[:render_data][:text][:string_contents] == "row 4" }
    assert_equal 0.0, row4[:bounding_box][:y], "scrolled down 4 rows"
    assert_equal false, Raw.set_scroll_position(Raw.hash_string("nope", 0, 0), [0, 0])
  end

  # A frame with a floating "tip" attached by id to "anchor" (which sits below
  # `filler` 1-unit rows), declared before or after it.
  def floating_frame(order, filler: 3, anchor: true, clip: :none)
    @ctx.layout do
      element(layout: { sizing: { width: grow, height: grow }, layout_direction: :top_to_bottom }) do
        filler.times { element(layout: { sizing: { width: fixed(1), height: fixed(1) } }) }
        tip = lambda do
          element(id: Raw.hash_string("tip", 0, 0), layout: { sizing: { width: fixed(2), height: fixed(1) } },
                  floating: { attach_to: :element_with_id, parent_id: Raw.hash_string("anchor", 0, 0)[:id],
                              offset: [1, 1], clip_to: clip })
        end
        anchor_box = -> { element(id: Raw.hash_string("anchor", 0, 0), layout: { sizing: { width: fixed(5), height: fixed(3) } }) }
        order == :tip_first ? (tip.call; anchor_box.call if anchor) : (anchor_box.call if anchor; tip.call)
      end
    end
  end

  def tip_position = Raw.get_element_data(Raw.hash_string("tip", 0, 0))[:bounding_box].values_at(:x, :y)

  # Issue: a floating element attached to an element id declared *later* in
  # the frame raised "floating_container_parent_not_found" on the first frame
  # and an "internal_error ... out of bounds array access" afterwards (clay
  # looked the parent up through the previous frame's hash map entry).
  def test_floating_parent_declared_after_its_floating_child
    [3, 3, 0, 5].each do |filler| # first frame, same frame again, parent at lower / higher index
      floating_frame(:tip_first, filler: filler)
      assert_empty @ctx.errors
      assert_equal [1.0, filler + 1.0], tip_position, "positioned against this frame's parent (filler #{filler})"
    end
    floating_frame(:anchor_first, filler: 2)
    assert_equal [1.0, 3.0], tip_position
  end

  # Issue: a parent that existed in an earlier frame but not this one was
  # silently used (stale position and dimensions); one never declared gave
  # clay's error without saying which id.
  def test_floating_parent_missing_this_frame
    [false, true].each do |existed_before|
      @ctx = new_context.tap { |c| c.raise_errors = false }
      floating_frame(:anchor_first) if existed_before
      floating_frame(:tip_first, anchor: false)
      anchor = Raw.hash_string("anchor", 0, 0)[:id]
      assert_equal [{ type: :floating_container_parent_not_found, parent_id: anchor,
                      message: "floating element attaches to element id #{anchor}, which wasn't declared this frame" }],
                   @ctx.errors
    end
    @ctx.raise_errors = true
    err = assert_raises(Clayrb::Core::LayoutError) { floating_frame(:tip_first, anchor: false) }
    assert_match(/attaches to element id \d+, which wasn't declared this frame/, err.message)
    floating_frame(:tip_first) # the context is still usable
    assert_empty @ctx.errors
  end

  # clip_to: :attached_parent needs the parent's clip when the floating
  # element is configured, so there the parent must come first.
  def test_floating_clip_to_attached_parent_needs_the_parent_first
    @ctx.raise_errors = false
    2.times do
      floating_frame(:tip_first, clip: :attached_parent)
      assert_equal [:floating_container_parent_not_found], @ctx.errors.map { |e| e[:type] }
      assert_match(/hasn't been declared yet this frame; declare the parent before it/, @ctx.errors[0][:message])
    end
    floating_frame(:anchor_first, clip: :attached_parent)
    assert_empty @ctx.errors
  end
end
