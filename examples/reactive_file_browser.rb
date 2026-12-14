# frozen_string_literal: true

# The file browser example (examples/file_browser.rb) rebuilt on
# clayrb-reactive: same model and look, with handlers on elements, computed
# previews, and frames drawn only when something changed.
#
#   bundle exec ruby examples/reactive_file_browser.rb [DIR]              # raylib window
#   bundle exec ruby examples/reactive_file_browser.rb --terminal [DIR]   # interactive TUI
#   bundle exec ruby examples/reactive_file_browser.rb --once [DIR]       # one frame to stdout
#
# Options: --select NAME (select NAME in DIR), --plain (with --once: no ANSI),
# --size WxH (raylib window, logical units).
#
# Keys: arrows / PgUp / PgDn / Home / End move, Enter or Right opens,
# Backspace / Left / Alt+Up goes to the parent, Ctrl+H (raylib) or "." (unless
# continuing a typed name) toggles hidden files, F5 reloads, typing jumps to
# matching names; Ctrl+C quits the TUI. Click to select, double-click to
# open, click breadcrumbs / column headers, drag or click the scrollbar, wheel
# scrolls.

require "optparse"
require_relative "reactive_file_browser/components"

# File names can be any bytes; OptionParser's regexps raise on invalid UTF-8.
fs = ->(arg) { arg.dup.force_encoding(Encoding.find("filesystem")) }
args = ARGV.map(&:b)
opts = { size: [1280, 800] }
OptionParser.new do |o|
  o.on("--terminal") { opts[:terminal] = true }
  o.on("--once") { opts[:once] = true }
  o.on("--plain") { opts[:plain] = true }
  o.on("--select NAME") { |v| opts[:select] = fs.(v) }
  o.on("--size WxH") { |v| opts[:size] = v.split("x").map { Integer(_1) } }
end.parse!(args)
path = File.expand_path(args.first ? fs.(args.first) : Dir.pwd)

props = { path: path, initial_selection: opts[:select] }

if opts[:terminal] || opts[:once]
  require "clayrb/reactive/terminal"
  require_relative "file_browser/terminal_main" # TerminalMedia
  cols, rows = Clayrb::Terminal.size
  rows -= 1 if opts[:once] # leave room for the shell prompt
  renderer = Clayrb::Terminal::Renderer.new(width: cols, height: rows)
  app = ReactiveFileBrowser::TimedApp.new(
    width: cols, height: rows, measure_text: renderer, root: ReactiveFileBrowser::Root,
    props: props.merge(metrics: FileBrowser::Theme::TERMINAL, media: FileBrowser::TerminalMedia.new, settle: 0)
  )
  app.provide(:wheel_notch, Clayrb::Reactive::Terminal::WHEEL_STEP)
  begin
    if opts[:once]
      commands = app.frame
      commands = app.frame while app.dirty? && app.frames < 5 # settle layout-dependent sizes
      puts opts[:plain] ? renderer.to_plain(commands) : renderer.to_ansi(commands)
    else
      Clayrb::Reactive::Terminal::Host.new(app, renderer).run
    end
  ensure
    app.dispose
  end
else
  require "clayrb/reactive/raylib"
  require_relative "file_browser/raylib_main" # RaylibMedia, fonts, codepoints
  main = FileBrowser::RaylibMain
  Clayrb::Raylib.load!
  Raylib.SetTraceLogLevel(Raylib::LOG_WARNING)
  fonts = [ENV["CLAYRB_FONT"] || main.find_font("sans"), main.find_font("monospace")].compact
  wheel_notch = 60
  media = FileBrowser::RaylibMedia.new
  begin
    Clayrb::Raylib.run(width: opts[:size][0], height: opts[:size][1], title: "clayrb reactive file browser",
                       fonts: fonts, codepoints: main::CODEPOINTS, background: [17, 17, 27],
                       scroll_speed: wheel_notch) do |window|
      Raylib.SetWindowMinSize(760, 480)
      app = ReactiveFileBrowser::TimedApp.new(
        width: window.width, height: window.height, measure_text: window.renderer, root: ReactiveFileBrowser::Root,
        props: props.merge(metrics: FileBrowser::Theme::RAYLIB, media: media)
      )
      app.provide(:wheel_notch, wheel_notch)
      begin
        Clayrb::Reactive::Raylib::Host.new(window, app).run
      ensure
        app.dispose
      end
    end
  ensure
    media.close
  end
end
