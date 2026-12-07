# frozen_string_literal: true

require_relative "test_helper"
require_relative "../../examples/shared/dashboard"

class TerminalSnapshotTest < Minitest::Test
  include SnapshotHelpers

  def test_mail_layout
    ui, renderer = terminal_ui(50, 10)
    cmds = ui.layout do |c|
      c.box(:root, width: :grow, height: :grow, padding: 1, gap: 1, direction: :row, border: { color: :blue }) do
        c.box(:nav, width: 12, height: :grow, direction: :column, padding: 1, border: { color: :gray }) do
          %w[Inbox Starred Sent Drafts].each { |n| c.text n }
        end
        c.box(:body, width: :grow, height: :grow, direction: :column, gap: 1) do
          c.text "Re: clay bindings"
          c.text "Wrapped text flows onto multiple lines when the column is too narrow to fit it."
        end
      end
    end
    assert_snapshot "mail_layout", renderer.to_plain(cmds)
  end

  def test_alignment_and_percent_sizing
    ui, renderer = terminal_ui(30, 10)
    cmds = ui.layout do |c|
      c.box(:root, width: :grow, height: :grow, direction: :column, gap: 0) do
        %i[left center right].each_with_index do |x, i|
          c.box([:row, i], width: :grow, height: 3, padding: [0, 1], align: [x, :center], border: { color: :white }) do
            c.text x.to_s
          end
        end
        c.box(:half, width: "50%", height: 1, align: :center) { c.text "50%" }
      end
    end
    assert_snapshot "alignment", renderer.to_plain(cmds)
  end

  def test_floating_tooltip_draws_on_top
    ui, renderer = terminal_ui(30, 6)
    cmds = ui.layout do |c|
      c.box(:root, width: :grow, height: :grow, padding: 1, direction: :column) do
        c.text "............................"
        c.text "............................"
        c.box(:anchor, width: 6, height: 1) do
          c.text "hover"
          c.box(:tip, padding: [0, 1], bg: :black, border: { color: :yellow },
                      floating: { to: :parent, attach: %i[left_bottom left_top], z: 10 }) do
            c.box(height: 3, padding: 1) { c.text "tooltip" }
          end
        end
      end
    end
    assert_snapshot "floating_tooltip", renderer.to_plain(cmds)
  end

  def test_scrolled_list
    ui, renderer = terminal_ui(20, 6)
    list = proc do |c|
      c.box(:frame, width: :grow, height: :grow, padding: 1, border: { color: :white }) do
        c.box(:list, width: :grow, height: :grow, direction: :column, scroll: :vertical) do
          20.times { |i| c.text "item #{i}" }
        end
      end
    end
    ui.layout(&list)
    ui.pointer(5, 2)
    ui.scroll(0, -0.3, dt: 0.016)
    assert_snapshot "scrolled_list", renderer.to_plain(ui.layout(&list))
  end

  def test_dashboard_example
    ui, renderer = terminal_ui(80, 20)
    cmds = ui.layout do |c|
      c.render Dashboard, unit: 1, text_size: 1, selected: 1, stats: DEMO_STATS, log: DEMO_LOG.first(5)
    end
    assert_snapshot "dashboard_80x20", renderer.to_plain(cmds)
  end
end
