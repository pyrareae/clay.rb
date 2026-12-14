# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# Keeps the examples from rotting.
class ExamplesTest < Minitest::Test
  ROOT = File.expand_path("../..", __dir__)

  def run_example(*args)
    env = { "COLUMNS" => "80", "LINES" => "24" }
    out, err, status = Open3.capture3(env, RbConfig.ruby, *args, chdir: ROOT)
    assert status.success?, "example #{args.first} failed:\n#{err}"
    out
  end

  def test_walkthrough_runs
    out = run_example("examples/walkthrough.rb")
    assert_includes out, "Layer 3: Components"
    assert_includes out, "one*", "hover demo should show the hovered button"
  end

  def test_terminal_demo_runs
    assert_includes run_example("examples/terminal_demo.rb", "--plain"), "Overview - clayrb"
  end

  def test_reactive_todo_runs
    out = run_example("examples/reactive_todo.rb", "--once")
    assert_includes out, "Try clayrb-reactive"
    assert_includes out, "3 items left"
  end

  def test_reactive_file_browser_matches_original_layout
    dir = File.join(ROOT, "gems/clayrb-signals")
    out = run_example("examples/reactive_file_browser.rb", "--once", "--plain", dir)
    original = run_example("examples/file_browser.rb", "--terminal", "--plain", dir)
    # Same toolbar, column headers and rows. (Panel heights can differ by a
    # row: the original's longer status text may wrap to two lines.)
    left = ->(text) { text.lines.map { _1[0, 46] }.grep(/Name|DIR|TXT/) }
    assert_equal original.lines.first, out.lines.first
    assert_equal left.(original), left.(out)
    assert_includes out, "frames"
  end
end
