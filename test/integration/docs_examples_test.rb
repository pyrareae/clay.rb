# frozen_string_literal: true

# Runs every runnable example in docs/ (```ruby run / ```ruby console) in
# CRuby, through the docs playground's own Ruby half (docs/assets/
# playground.rb) with the browser stubbed out: a fake `js` gem and a fake
# Clayrb::Web window. Each canvas example then gets a few frames, the
# pointer swept and clicked over a grid, and some typing, so handlers run
# too. Any exception or warning fails the example.
require_relative "test_helper"
require "stringio"

# --- a browser-less `js` gem, just enough for playground.rb and examples ---
module JS
  Null = Object.new.freeze
  Undefined = Object.new.freeze
  True = true
  False = false

  # localStorage and friends, as plain Ruby.
  class FakeStorage
    def initialize = @items = {}
    def getItem(key) = @items.fetch(key.to_s, Null)
    def setItem(key, value) = @items[key.to_s] = value.to_s
    def removeItem(key) = @items.delete(key.to_s)
    def [](name) = name.to_sym == :localStorage ? self : Undefined
  end

  def self.global = @global ||= FakeStorage.new
  def self.reset! = @global = nil
end
$LOADED_FEATURES << File.join($LOAD_PATH.first || ".", "js.rb")
module Kernel
  alias __docs_require require
  def require(name) = name == "js" ? false : __docs_require(name)
end

require "clayrb/reactive/web"

# Stands in for Clayrb::Web::Window: records handlers and frame requests,
# lets the test drive them.
class FakeWebWindow
  attr_reader :renderer, :frames, :options

  Measurer = Struct.new(:dummy) do
    def measure_text(text, config)
      size = config[:font_size].to_f
      size = 16.0 if size.zero?
      [text.to_s.length * size * 0.55, (size * 1.25).round]
    end

    def load_image(_src) = Object.new
  end

  def initialize(**options)
    @options = options
    @renderer = Measurer.new
    @handlers = Hash.new { |h, k| h[k] = [] }
    @pending = []
    @frames = 0
    @closed = false
  end

  def width = 720.0
  def height = 360.0
  def scale = 1.0
  def on(event, &block) = @handlers[event] << block
  def emit(event, *args) = @handlers[event].each { |h| h.call(*args) }
  def request_frame(&block) = (@pending << block unless @closed)
  def timeout(_seconds, &) = 1
  def clear_timeout(_id) = nil
  def render(_commands) = @frames += 1
  def focus = nil
  def focused? = true
  def close = @closed = true
  def closed? = @closed

  def animate(ui, &block)
    3.times { render(ui.layout(&block)) }
    self
  end

  # Runs requested frames until none are left (bounded: a layout that
  # depends on its own bounds may take a few).
  def flush
    20.times do
      break if @pending.empty?

      @pending.shift.call
    end
  end
end

Clayrb::Web.define_singleton_method(:window) do |_canvas = "canvas", **options|
  FakeWebWindow.new(**options).tap { |w| DocsExamplesTest.windows << w }
end

require_relative "../../docs/assets/playground"

class DocsExamplesTest < Minitest::Test
  DOCS = File.expand_path("../../docs", __dir__)
  FENCE = /^```ruby (run|console)\b[^\n]*\n(.*?)^```[ \t]*$/m

  def self.windows = @windows ||= []

  Dir.glob("**/*.md", base: DOCS).sort.each do |file|
    File.read(File.join(DOCS, file)).scan(FENCE).each_with_index do |(mode, code), i|
      line = File.read(File.join(DOCS, file))[/\A.*?(?=^```ruby #{mode}[^\n]*\n#{Regexp.escape(code)})/m].count("\n") + 1
      define_method("test_#{file.tr('/.-', '_')}_#{i + 1}_line_#{line}") { run_example(code, mode, "#{file}:#{line}") }
    end
  end

  def run_example(code, mode, where)
    self.class.windows.clear
    JS.reset!
    out, err = capture_io do
      id = "test-#{where}"
      ok = Playground.run(id, code, mode == "run" ? Object.new : nil)
      self.class.windows.each { |w| exercise(w) } if ok
      Playground.stop(id)
    end
    assert err.empty?, "#{where} wrote to stderr:\n#{err.lines.first(12).join}"
    if mode == "console"
      refute_empty out, "#{where}: a console example should print something"
    else
      refute_empty self.class.windows, "#{where}: a canvas example should open a window"
      assert self.class.windows.all? { |w| w.frames.positive? }, "#{where}: nothing was drawn"
    end
  end

  # A few frames, then the pointer over a grid (hover, click), typing.
  def exercise(window)
    window.flush
    (20..window.height.to_i).step(36) do |y|
      (20..window.width.to_i).step(60) do |x|
        window.emit(:pointer, x.to_f, y.to_f, false)
        window.flush
        window.emit(:pointer, x.to_f, y.to_f, true)
        window.emit(:pointer, x.to_f, y.to_f, false)
        window.flush
      end
    end
    "Hi!".each_char { |ch| window.emit(:text, ch) }
    window.emit(:key, :enter, [])
    window.emit(:key, :tab, [])
    window.emit(:wheel, 0.0, -40.0)
    window.flush
  end
end
