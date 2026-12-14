# frozen_string_literal: true

require_relative "test_helper"
require "tmpdir"
require "clayrb/reactive/terminal"
require_relative "../../examples/file_browser/terminal_main" # TerminalMedia
require_relative "../../examples/reactive_file_browser/components"

# The reactive file browser in a 100x24 terminal, driven through the
# terminal host's event handling (raw input bytes in, plain text out).
class ReactiveFileBrowserTest < Minitest::Test
  RFB = ReactiveFileBrowser

  def setup
    @dir = Dir.mktmpdir("rfb")
    Dir.mkdir(File.join(@dir, "sub"))
    File.write(File.join(@dir, "sub", "inner.txt"), "inside\n")
    60.times { |i| File.write(File.join(@dir, format("file%02d.txt", i)), "line of file #{i}\n" * (i + 1)) }
    File.write(File.join(@dir, ".hidden"), "")
    @renderer = Clayrb::Terminal::Renderer.new(width: 100, height: 24)
    @app = RFB::TimedApp.new(width: 100, height: 24, measure_text: @renderer, root: RFB::Root,
                             props: { path: @dir, metrics: FileBrowser::Theme::TERMINAL,
                                      media: FileBrowser::TerminalMedia.new, settle: 0 })
    @app.provide(:wheel_notch, Clayrb::Reactive::Terminal::WHEEL_STEP)
    @host = Clayrb::Reactive::Terminal::Host.new(@app, @renderer)
    @input = Clayrb::Reactive::Terminal::Input.new
    settle
  end

  def teardown
    @app.dispose
    Clayrb::Signals::Runtime.reset!
    FileUtils.rm_rf(@dir)
  end

  # Frames until nothing is dirty; returns the last screen.
  def settle
    frames = 0
    while @app.dirty?
      @screen = @renderer.to_plain(@app.frame)
      frames += 1
      flunk "frames don't settle" if frames > 5
    end
    @screen
  end

  def screen = settle || @screen
  def browser = @app.components.each.first.instance_variable_get(:@state).browser
  def selected_name = browser.selected_entry&.name
  def type(bytes) = (@input.feed(bytes) + @input.flush).each { |e| @host.apply(e) }

  # SGR cell (1-based) at an element's center.
  def cell(id, dy: 0)
    b = @app.ui.bounds(id) or flunk "no element #{id.inspect}"
    [(b[:x] + (b[:width] / 2)).floor + 1, (b[:y] + (b[:height] / 2)).floor + 1 + dy]
  end

  def click(id)
    col, row = cell(id)
    type("\e[<0;#{col};#{row}M\e[<0;#{col};#{row}m")
    settle
  end

  def test_initial_screen_and_idle
    assert_includes screen, "sub"
    assert_includes screen, "61 items (1 dirs, 60 files)"
    refute @app.dirty?, "nothing changes: no frames"
  end

  def test_keys_and_typeahead
    type("\e[B\e[B") # down twice: sub, file00, file01
    settle
    assert_equal "file01.txt", selected_name
    type("file4")
    settle
    assert_equal "file40.txt", selected_name
    assert_includes screen, "line of file 40"
    type("\e[H") # Home
    type("\r")   # open sub
    settle
    assert_equal File.join(@dir, "sub"), browser.path
    type("\x7f") # Backspace: back up, sub selected again
    settle
    assert_equal "sub", selected_name
  end

  def test_click_selects_and_double_click_opens
    click([:row, 3])
    assert_equal "file02.txt", selected_name
    click([:row, 0])
    click([:row, 0])
    assert_equal File.join(@dir, "sub"), browser.path
  end

  def test_header_sort_and_breadcrumbs
    click(%i[header name])
    assert_equal "file59.txt", browser.entries[1].name # reversed (directories stay first)
    click(%i[header size])
    assert_equal :size, browser.listing.sort
    click([:crumb, 0])
    assert_equal "/", browser.path
  end

  def test_wheel_and_scrollbar
    col, row = cell(:list_view)
    type("\e[<65;#{col};#{row}M")
    settle
    assert_equal 3.0, browser.scroll_y

    before = browser.scroll_y
    col, row = cell(:thumb)
    type("\e[<0;#{col};#{row}M\e[<32;#{col};#{row + 5}M\e[<0;#{col};#{row + 5}m")
    settle
    assert_operator browser.scroll_y, :>, before + 5, "dragging the thumb scrolls"

    dragged = browser.scroll_y
    thumb = @app.ui.bounds(:thumb)
    track = @app.ui.bounds(:scrollbar)
    col = track[:x].floor + 1
    row = (track[:y] + 1).floor + 1
    assert_operator row - 1, :<, thumb[:y], "clicking above the thumb"
    type("\e[<0;#{col};#{row}M\e[<0;#{col};#{row}m")
    settle
    assert_operator browser.scroll_y, :<, dragged, "pages up"
  end

  def test_dot_toggles_hidden_unless_typing_a_name
    type(".")
    settle
    assert browser.show_hidden?
    assert_includes screen, "Hidden: on"
    assert_includes screen, ".hidden"
    type("file1.") # continues a name: typeahead, not a toggle
    settle
    assert browser.show_hidden?
    assert_equal "file10.txt", selected_name
  end
end
