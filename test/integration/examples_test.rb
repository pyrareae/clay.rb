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
end
