# frozen_string_literal: true

# A file browser with an image/text preview pane and a file-info panel.
# Stress-tests clayrb with big directories (try /usr/bin or /usr/lib64).
#
#   bundle exec ruby examples/file_browser.rb [DIR]                # raylib window
#   bundle exec ruby examples/file_browser.rb --terminal [DIR]     # one frame to stdout
#   bundle exec ruby examples/file_browser.rb --terminal --live    # interactive TUI (q quits)
#   bundle exec ruby examples/file_browser.rb --terminal --plain   # no ANSI colours
#
# Raylib options:
#   --select NAME          select NAME in DIR on startup
#   --size 1280x800        window size (logical units)
#   --frames N             quit after N frames
#   --screenshot out.png   save the last frame (with --frames)
#   --keys down,down,enter feed keys on the first frames (scripted screenshots)
#   --bench                print per-frame timings on exit
#
# Keys: arrows / PgUp / PgDn / Home / End move, Enter or Right opens,
# Backspace / Left / Alt+Up goes to the parent, Ctrl+H (raylib) or "." (TUI,
# where Ctrl+H is Backspace) toggles hidden files, F5 reloads, typing jumps to
# matching names ("." in the TUI only when continuing a typed name). Click to
# select, double-click to open, click breadcrumbs / column headers, drag the
# scrollbar, wheel scrolls the list or the text preview.

require "optparse"

# File names can be any bytes, but OptionParser matches args with regexps,
# which raise on invalid UTF-8: parse binary copies, then retag the names.
fs = ->(arg) { arg.dup.force_encoding(Encoding.find("filesystem")) }
args = ARGV.map(&:b)
opts = { size: [1280, 800] }
OptionParser.new do |o|
  o.on("--terminal") { opts[:terminal] = true }
  o.on("--live") { opts[:live] = true }
  o.on("--plain") { opts[:plain] = true }
  o.on("--select NAME") { |v| opts[:select] = fs.(v) }
  o.on("--size WxH") { |v| opts[:size] = v.split("x").map { Integer(_1) } }
  o.on("--frames N", Integer) { |v| opts[:frames] = v }
  o.on("--screenshot PATH") { |v| opts[:screenshot] = File.expand_path(fs.(v)) }
  o.on("--keys LIST") { |v| opts[:keys] = v.split(",").map(&:to_sym) }
  o.on("--bench") { opts[:bench] = true }
end.parse!(args)
path = File.expand_path(args.first ? fs.(args.first) : Dir.pwd)

if opts[:terminal]
  require_relative "file_browser/terminal_main"
  if opts[:live]
    FileBrowser::TerminalMain.live(path)
  else
    FileBrowser::TerminalMain.once(path, plain: opts[:plain], select: opts[:select])
  end
else
  require_relative "file_browser/raylib_main"
  FileBrowser::RaylibMain.run(path, **opts.slice(:size, :select, :frames, :screenshot, :keys, :bench))
end
