# frozen_string_literal: true

require "minitest/autorun"
require "clayrb/reactive"

class ReactiveTest < Minitest::Test
  R = Clayrb::Reactive
  S = Clayrb::Signals

  # 1 unit per character, 1 unit per line.
  MONO = ->(text, _config) { [text.length, 1] }

  # Manually advanced clock.
  class Clock
    attr_accessor :now

    def initialize = @now = 0.0
    def call = @now
    def advance(seconds) = @now += seconds
  end

  def setup
    @clock = Clock.new
  end

  def teardown
    @app&.dispose
    S::Runtime.reset!
  end

  def app(width: 40, height: 10, **opts, &block)
    @app = R::App.new(width: width, height: height, measure_text: MONO, clock: @clock, **opts, &block)
  end

  # Text of every text command, in order.
  def texts(commands) = commands.select { |c| c[:command_type] == :text }.map { |c| c[:render_data][:text][:string_contents] }

  # Center of an element from the last frame.
  def center(id)
    b = @app.ui.bounds(id) or raise "no element #{id.inspect}"
    [b[:x] + (b[:width] / 2.0), b[:y] + (b[:height] / 2.0)]
  end

  def click(id, app = @app)
    x, y = center(id)
    app.pointer(x, y, down: true)
    app.pointer(x, y, down: false)
  end
end
