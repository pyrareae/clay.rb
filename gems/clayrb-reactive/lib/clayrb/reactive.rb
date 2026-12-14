# frozen_string_literal: true

require "clayrb"
require "clayrb/signals"
require_relative "reactive/version"
require_relative "reactive/events"
require_relative "reactive/timers"
require_relative "reactive/component"
require_relative "reactive/components"
require_relative "reactive/builder"
require_relative "reactive/app"

module Clayrb
  # Reactive layer over the clayrb DSL, in the style of Vue and Solid:
  # components with state that survives frames, signals (Clayrb::Signals),
  # event handlers on elements, and frames drawn only when something changed.
  #
  #     require "clayrb/reactive"
  #     require "clayrb/reactive/terminal"
  #
  #     class Counter < Clayrb::Reactive::Component
  #       def setup = @count = signal(0)
  #
  #       def render(c)
  #         c.box(id(:button), padding: [0, 1], bg: :blue, on_click: -> { @count.value += 1 }) do
  #           c.text "Clicked #{@count.value} times"
  #         end
  #       end
  #     end
  #
  #     Clayrb::Reactive::Terminal.run(root: Counter)
  #
  # See App for driving it yourself, Component and Builder#box for the API.
  module Reactive
  end
end
