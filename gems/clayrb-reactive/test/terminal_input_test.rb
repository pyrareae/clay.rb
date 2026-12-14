# frozen_string_literal: true

require_relative "test_helper"
require "clayrb/reactive/terminal/input"

class TerminalInputTest < Minitest::Test
  def parse(*chunks, flush: true)
    input = Clayrb::Reactive::Terminal::Input.new
    events = chunks.flat_map { input.feed(_1) }
    flush ? events + input.flush : events
  end

  def test_text_and_control_keys
    assert_equal [[:text, "h"], [:text, "é"], [:key, :enter, []], [:key, :tab, []], [:key, :backspace, []],
                  [:key, :a, [:ctrl]], [:key, :backspace, []]],
                 parse("hé\r\t\x7f\x01\b")
  end

  def test_arrows_and_modifiers
    assert_equal [[:key, :up, []], [:key, :left, [:ctrl]], [:key, :right, %i[shift]], [:key, :tab, [:shift]],
                  [:key, :f1, []]],
                 parse("\e[A\e[1;5D\e[1;2C\e[Z\eOP")
  end

  def test_tilde_keys
    assert_equal [[:key, :delete, []], [:key, :page_down, []], [:key, :f5, []], [:key, :home, [:alt]]],
                 parse("\e[3~\e[6~\e[15~\e[1;3~")
  end

  def test_alt_and_escape
    assert_equal [[:key, :x, [:alt]], [:key, :x, %i[alt shift]], [:key, :escape, []]], parse("\ex\eX\e")
  end

  def test_split_sequences_wait_for_the_rest
    assert_equal [], parse("\e[", flush: false)
    assert_equal [[:key, :up, []]], parse("\e[", "A")
    assert_equal [[:mouse, 0, 5, 7, true, false, []]], parse("\e[<0;5", ";7M")
    assert_equal [[:text, "é"]], parse("\xC3".b, "\xA9".b)
  end

  def test_mouse
    assert_equal [[:mouse, 0, 1, 2, true, false, []], [:mouse, 0, 1, 2, false, false, []],
                  [:mouse, 3, 4, 4, true, true, []], [:mouse, 65, 3, 3, true, false, [:ctrl]]],
                 parse("\e[<0;1;2M\e[<0;1;2m\e[<35;4;4M\e[<81;3;3M")
  end

  def test_unknown_sequences_dropped
    assert_equal [[:text, "a"]], parse("\e[?25ha")
  end
end

class TerminalHostTest < ReactiveTest
  def test_frames_end_rows_with_crlf
    require "clayrb/reactive/terminal"
    renderer = Clayrb::Terminal::Renderer.new(width: 10, height: 3)
    @app = R::App.new(width: 10, height: 3, measure_text: renderer) { |c| c.text "hi" }
    out = StringIO.new
    host = Clayrb::Reactive::Terminal::Host.new(@app, renderer, output: out)
    host.send(:draw)
    assert_equal 2, out.string.scan("\r\n").size
    refute_match(/[^\r]\n/, out.string, "raw mode: a bare LF doesn't return to column 0")
  end
end
