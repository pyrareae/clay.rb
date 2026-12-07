# frozen_string_literal: true

# Cross-gem tests: DSL (clayrb) + terminal renderer (clayrb-terminal) on top of
# clayrb-core. These live at the monorepo root because no published gem
# depends on both the DSL and a renderer.

require "minitest/autorun"
require "fileutils"
require "clayrb"
require "clayrb/terminal"

module SnapshotHelpers
  SNAPSHOT_DIR = File.expand_path("snapshots", __dir__)

  # Compares `actual` with test/integration/snapshots/<name>.txt.
  #   UPDATE_SNAPSHOTS=1 rake test:integration   # rewrite snapshots
  # A missing snapshot is written and the test fails so it gets reviewed.
  def assert_snapshot(name, actual)
    path = File.join(SNAPSHOT_DIR, "#{name}.txt")
    if ENV["UPDATE_SNAPSHOTS"] || !File.exist?(path)
      existed = File.exist?(path)
      File.write(path, actual + "\n")
      flunk "snapshot #{name} was missing - wrote #{path}, review and re-run" unless existed || ENV["UPDATE_SNAPSHOTS"]
      return
    end
    expected = File.read(path).chomp("\n")
    assert expected == actual, "snapshot #{name} differs (UPDATE_SNAPSHOTS=1 to accept):\n" \
                               "--- expected\n#{expected}\n--- actual\n#{actual}"
  end

  def terminal_ui(width, height)
    renderer = Clayrb::Terminal::Renderer.new(width: width, height: height)
    [Clayrb::UI.new(width: width, height: height, measure_text: renderer), renderer]
  end
end
