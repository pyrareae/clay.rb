# frozen_string_literal: true

require "clayrb/core"
require_relative "web/version"
require_relative "web/encoder"
require_relative "web/keys"
require_relative "web/renderer"

module Clayrb
  # Browser renderer for clay render commands: Ruby runs in ruby.wasm, draws
  # on a <canvas> through the JavaScript half in js/clayrb-web.js.
  #
  #     window = Clayrb::Web.window("#app", background: "#1e1e2e")
  #     ui = Clayrb::UI.new(width: window.width, height: window.height, measure_text: window.renderer)
  #     window.animate(ui) { |c| c.box(:root, width: :grow, height: :grow) { c.text "hi" } }
  #
  # See web/README.md in the repository for building ruby.wasm with clayrb.
  module Web
    module_function

    # A Window around a canvas in the page (needs ruby.wasm and the js gem).
    # @param canvas [String, JS::Object] CSS selector or <canvas> element
    # @param options Window.new options (fonts:, background:, line_height:, ...)
    def window(canvas = "canvas", **options)
      require_relative "web/window"
      Window.new(canvas, **options)
    end
  end
end
