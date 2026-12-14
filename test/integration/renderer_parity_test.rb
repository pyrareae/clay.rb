# frozen_string_literal: true

require_relative "test_helper"

begin
  require "clayrb/raylib"
  require_relative "../../gems/clayrb-raylib/test/test_helper_backend"
rescue LoadError
  # raylib group not installed - parity test is skipped below
end

# One layout, two renderers: everything a renderer needs comes through
# clayrb-core's render commands.
class RendererParityTest < Minitest::Test
  include SnapshotHelpers

  def layout(c)
    c.box(:root, width: :grow, height: :grow, padding: 1, gap: 1, direction: :column, bg: :black) do
      c.text "parity", color: :white
      c.box(:panel, width: :grow, height: :grow, bg: :gray, border: { color: :red, width: 1 })
    end
  end

  def test_same_commands_drive_both_renderers
    skip "clayrb-raylib not available" unless defined?(Clayrb::Raylib::Renderer)

    gl = RecordingBackend.new
    raylib = Clayrb::Raylib::Renderer.new(backend: gl)
    ui = Clayrb::UI.new(width: 200, height: 100, measure_text: raylib)
    cmds = ui.layout { |c| layout(c) }
    types = cmds.map { |x| x[:command_type] }
    assert_equal %i[rectangle text rectangle border], types

    raylib.render(cmds)
    assert_includes gl.names, :DrawTextEx
    assert_equal 2 + 4, gl.names.count(:DrawRectangle), "2 backgrounds + 4 border edges"

    term_ui, term = terminal_ui(20, 6)
    term_cmds = term_ui.layout { |c| layout(c) }
    assert_equal types, term_cmds.map { |x| x[:command_type] }
    assert_includes term.to_plain(term_cmds), "parity"
  end

  # raylib's scissor mode doesn't nest; the renderer keeps its own clip stack.
  def test_nested_clip_boxes_from_a_real_layout
    skip "clayrb-raylib not available" unless defined?(Clayrb::Raylib::Renderer)

    gl = RecordingBackend.new
    raylib = Clayrb::Raylib::Renderer.new(backend: gl)
    ui = Clayrb::UI.new(width: 200, height: 100, measure_text: raylib)
    cmds = ui.layout do |c|
      c.box(:outer, width: 100, height: 60, direction: :column, clip: true) do
        c.box(:inner, width: 150, height: 40, clip: true) do
          c.box(:content, width: 300, height: 300, bg: :red)
        end
        c.box(:after, width: 50, height: 50, bg: :blue)
      end
    end
    raylib.render(cmds)
    scissors = gl.calls.select { |x| %i[BeginScissorMode EndScissorMode].include?(x[0]) }
    begins = scissors.select { |c| c[0] == :BeginScissorMode }
    assert_equal [0, 0, 100, 60], begins[0][1..]
    assert_equal [0, 0, 100, 40], begins[1][1..], "inner clip is intersected with the outer one"
    assert_equal begins[0], begins[2], "outer clip is restored after the inner one ends"
    assert_equal :EndScissorMode, scissors.last[0]
    restored = gl.calls.rindex { |c| c[0] == :BeginScissorMode }
    ended = gl.calls.rindex { |c| c[0] == :EndScissorMode }
    assert gl.calls[restored..ended].any? { |c| c[0] == :DrawRectangle }, "later siblings draw inside the restored clip"
  end
end
