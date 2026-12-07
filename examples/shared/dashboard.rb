# frozen_string_literal: true

# A renderer-agnostic layout used by both terminal_demo.rb and raylib_demo.rb.
# The only renderer-specific input is `unit` (terminal: 1 cell, raylib: ~8px)
# and the text size.
class Dashboard < Clayrb::Component
  BG = "#1e1e2e"
  PANEL = "#313244"
  HOVER = "#45475a"
  TEXT = "#cdd6f4"
  MUTED = "#7f849c"
  ACCENT = "#89b4fa"
  COLORS = ["#f38ba8", "#a6e3a1", "#f9e2af", "#89b4fa", "#cba6f7"].freeze

  NAV = %w[Overview Builds Deploys Metrics Settings].freeze

  def initialize(unit:, text_size:, selected: 0, stats: {}, log: [])
    @u = unit
    @size = text_size
    @selected = selected
    @stats = stats
    @log = log
  end

  def render(c)
    u = @u
    c.box(:root, width: :grow, height: :grow, direction: :row, bg: BG) do
      sidebar(c, u)
      c.box(:main, width: :grow, height: :grow, direction: :column, padding: u, gap: u) do
        c.text "#{NAV[@selected]} - clayrb", color: TEXT, size: @size * 1.5
        c.box(:stats, width: :grow, direction: :row, gap: u) do
          @stats.each_with_index do |(label, value), i|
            c.box([:stat, i], width: :grow, padding: u, direction: :column, gap: u / 2,
                              bg: PANEL, radius: u, border: { color: COLORS[i % COLORS.size], width: [u / 4, 1].max }) do
              c.text label, color: MUTED, size: @size
              c.text value.to_s, color: TEXT, size: @size * 2
            end
          end
        end
        c.box(:log, width: :grow, height: :grow, padding: u, gap: u / 4, direction: :column,
                    bg: PANEL, radius: u, scroll: :vertical) do
          @log.each_with_index do |line, i|
            c.text line, color: i.even? ? TEXT : MUTED, size: @size
          end
        end
      end
    end
  end

  private

  def sidebar(c, u)
    c.box(:sidebar, width: 18 * u, height: :grow, direction: :column, padding: u, gap: u / 2, bg: PANEL) do
      c.text "clayrb", color: ACCENT, size: @size * 1.5
      NAV.each_with_index do |name, i|
        c.box([:nav, i], width: :grow, padding: [u / 4, u / 2]) do
          active = i == @selected || c.hovered?
          c.box(width: :grow, padding: [0, u / 2], bg: active ? HOVER : PANEL, radius: u / 2) do
            c.text name, color: i == @selected ? ACCENT : TEXT, size: @size
          end
        end
      end
    end
  end
end

DEMO_STATS = { "Builds" => 128, "Passing" => "97%", "Deploys" => 12, "p95 ms" => 41 }.freeze
DEMO_LOG = Array.new(40) { |i| "[12:#{format('%02d', i)}] job ##{1000 + i} #{%w[queued started passed deployed][i % 4]}" }.freeze
