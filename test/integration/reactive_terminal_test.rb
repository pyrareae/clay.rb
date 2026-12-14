# frozen_string_literal: true

require_relative "test_helper"
require "clayrb/reactive/terminal"
require_relative "../../examples/reactive_todo/app"

# clayrb-reactive's terminal host driving the todo example: raw input events
# in, plain text out. (No tty: Host#apply is what the input loop calls.)
class ReactiveTerminalTest < Minitest::Test
  def setup
    @renderer = Clayrb::Terminal::Renderer.new(width: 50, height: 12)
    @store = ReactiveTodo::Store.new(%w[alpha beta])
    @app = Clayrb::Reactive::App.new(width: 50, height: 12, measure_text: @renderer, root: ReactiveTodo::App,
                                     props: { theme: ReactiveTodo::TERMINAL, store: @store,
                                              clock: -> { Time.at(0).utc } })
    @host = Clayrb::Reactive::Terminal::Host.new(@app, @renderer)
    @input = Clayrb::Reactive::Terminal::Input.new
  end

  def teardown
    @app.dispose
    Clayrb::Signals::Runtime.reset!
  end

  def screen
    @renderer.to_plain(@app.frame) while @app.dirty?
    @renderer.to_plain(@app.frame)
  end

  def type(bytes) = (@input.feed(bytes) + @input.flush).each { |e| @host.apply(e) }

  # 1-based cell of a todo row's first character.
  def row_cell(title)
    line = screen.lines.index { |l| l.include?(title) } or flunk "#{title} not on screen"
    [screen.lines[line].index(title) + 1, line + 1]
  end

  def test_typing_adds_a_todo
    screen # first frames: mounts and focuses the field
    type("gamma\r")
    assert_equal %w[alpha beta gamma], @store.todos.map(&:title)
    assert_includes screen, "[ ] gamma"
    assert_includes screen, "3 items left"
  end

  def test_click_toggles_and_filter
    col, row = row_cell("beta")
    type("\e[<0;#{col};#{row}M\e[<0;#{col};#{row}m")
    assert @store.todos[1].done
    assert_includes screen, "[x] beta"

    col, row = screen.lines.each_with_index.find { |l, _| l.include?(" done ") }.then { |l, i| [l.index(" done ") + 2, i + 1] }
    type("\e[<0;#{col};#{row}M\e[<0;#{col};#{row}m")
    assert_equal :done, @store.filter
    refute_includes screen, "alpha"
  end

  def test_hover_shows_delete_and_ctrl_c_quits
    col, row = row_cell("alpha")
    type("\e[<35;#{col};#{row}M") # motion, no button
    assert_includes screen.lines[row - 1], "delete"
    type("\x03")
    assert @app.quit?
  end
end
