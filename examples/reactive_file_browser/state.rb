# frozen_string_literal: true

require "clayrb/signals"
require_relative "../file_browser/model"

module ReactiveFileBrowser
  # Reactive wrapper around the plain FileBrowser::Browser model (which stays
  # signal-free and unit tested on its own).
  #
  # All mutations go through #change, which bumps one version signal; reads
  # through #browser track it. That's coarse, but the derived values below
  # are computeds that cut the change off when their result is the same:
  # scrolling bumps the version, `selected_entry` recomputes to the same
  # Entry, so `preview` (which reads files) doesn't recompute.
  class State
    extend Clayrb::Signals::Attrs

    def initialize(path, row_height:, view_height:)
      @browser = FileBrowser::Browser.new(path, row_height: row_height, view_height: view_height)
      @version = Clayrb::Signals.signal(0, equals: false)
    end

    # The model, tracked.
    def browser
      @version.value
      @browser
    end

    # Mutates the model and notifies readers. Returns the block's value.
    def change
      result = yield @browser
      @version.notify
      result
    end

    computed_attr(:listing) { browser.listing }
    computed_attr(:selected_entry) { browser.selected_entry }
    computed_attr(:breadcrumbs) { browser.breadcrumbs }
    # Reads the file: only recomputed when the selected Entry changes.
    computed_attr(:preview) { (entry = selected_entry) && FileBrowser::Preview.for(entry) }
    computed_attr(:info_rows) { FileBrowser::FileInfo.rows(selected_entry, preview) }

    # Scrollbar thumb [top, height] in layout units, or nil if it all fits.
    def thumb(min_height)
      b = browser
      return nil if b.max_scroll <= 0

      track = b.view_height
      height = [track * track / b.content_height, min_height].max.clamp(0, track)
      [(track - height) * b.scroll_y / b.max_scroll, height]
    end

    # The list viewport's height, from the layout. Only notifies on change.
    def view_height=(height)
      return if height == @browser.view_height

      change { |b| b.view_height = height }
    end
  end
end
