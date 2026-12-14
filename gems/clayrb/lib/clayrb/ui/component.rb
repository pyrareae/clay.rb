# frozen_string_literal: true

module Clayrb
  # Optional base class for reusable pieces of UI.
  #
  #     class Badge < Clayrb::Component
  #       def initialize(label:, color: :blue) = (@label, @color = label, color)
  #
  #       def render(c)
  #         c.box(bg: @color, padding: [0, 1]) { c.text @label }
  #       end
  #     end
  #
  #     c.render Badge, label: "new"
  #
  # A block passed to `c.render` is forwarded as the component's children:
  #
  #     def render(c, &children) = c.box(CARD) { children&.call(c) }
  class Component
    def render(_builder)
      raise NotImplementedError, "#{self.class} must implement #render(builder)"
    end
  end
end
