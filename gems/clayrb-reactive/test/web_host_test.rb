# frozen_string_literal: true

require_relative "test_helper"
require "clayrb/reactive/web"

# Clayrb::Reactive::Web::Host against a fake Clayrb::Web::Window (the real
# one needs a browser): frames only when dirty, timeouts for timers.
class WebHostTest < ReactiveTest
  class FakeWindow
    attr_reader :frames_requested, :timeouts, :cleared, :rendered

    def initialize
      @handlers = Hash.new { |h, k| h[k] = [] }
      @frames_requested = 0
      @frame = nil
      @timeouts = {}
      @cleared = []
      @rendered = 0
      @next_id = 0
    end

    def on(event, &block) = @handlers[event] << block
    def emit(event, *args) = @handlers[event].each { |h| h.call(*args) }

    def request_frame(&block)
      @frame = block
      @frames_requested += 1
    end

    # Runs the pending animation frame, if any.
    def animation_frame
      frame = @frame
      @frame = nil
      frame&.call
    end

    def pending_frame? = !@frame.nil?

    def timeout(seconds, &block)
      @timeouts[@next_id += 1] = [seconds, block]
      @next_id
    end

    def clear_timeout(id)
      @cleared << id
      @timeouts.delete(id)
    end

    def fire_timeout
      id, (_, block) = @timeouts.first
      @timeouts.delete(id)
      block.call
    end

    def render(_commands) = @rendered += 1
  end

  def host(&block)
    @window = FakeWindow.new
    app(&block)
    R::Web::Host.new(@window, @app).start
  end

  def test_draws_the_first_frame_then_idles
    host { |c| c.text "hi" }
    assert @window.pending_frame?
    @window.animation_frame
    assert_equal 1, @window.rendered
    refute @window.pending_frame?
    assert_empty @window.timeouts
  end

  def test_input_that_changes_state_asks_for_a_frame
    count = S::Signal.new(0)
    host do |c|
      c.box(:button, width: 10, height: 2, on_click: -> { count.value += 1 }) { c.text "n=#{count.value}" }
    end
    @window.animation_frame
    x, y = center(:button)
    @window.emit(:pointer, x, y, true)
    @window.emit(:pointer, x, y, false)
    assert @window.pending_frame?
    @window.animation_frame
    assert_equal 2, @window.rendered
    assert_equal 1, count.value
  end

  def test_timers_become_timeouts
    fired = false
    host { |c| c.text "x" }
    @app.after(2) { fired = true }
    @window.animation_frame
    assert_equal [2.0], @window.timeouts.values.map(&:first)
    @clock.advance(2)
    @window.fire_timeout
    assert fired
  end

  def test_an_earlier_timer_replaces_the_timeout
    host { |c| c.text "x" }
    @window.animation_frame
    @app.after(5) {}
    first = @window.timeouts.keys.first
    @app.after(1) {}
    assert_includes @window.cleared, first
    assert_equal [1.0], @window.timeouts.values.map(&:first)
  end

  def test_resize_and_image_load_redraw
    host { |c| c.text "x" }
    @window.animation_frame
    @window.emit(:resize, 50, 20)
    assert_equal [50, 20], [@app.width, @app.height]
    assert @window.pending_frame?
    @window.animation_frame
    @window.emit(:image)
    assert @window.pending_frame?
  end

  def test_quit_stops
    h = host { |c| c.text "x" }
    @window.animation_frame
    @app.quit!
    @app.invalidate!
    assert h.stopped?
  end

  def test_errors_in_a_frame_are_reported_not_raised
    boom = S::Signal.new(false)
    host { |c| boom.value ? raise("boom") : c.text("ok") }
    @window.animation_frame
    boom.value = true
    _, err = capture_io { @window.animation_frame }
    assert_match(/boom/, err)
  end
end
