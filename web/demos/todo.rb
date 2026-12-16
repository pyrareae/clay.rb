# frozen_string_literal: true

# The reactive todo example (examples/reactive_todo) in the browser.
# Type and press Enter to add; click a row to toggle it; hover for delete.
require "clayrb/reactive/web"
require_relative "../examples/reactive_todo/app"

store = ReactiveTodo::Store.new(["Try clayrb in the browser", "Click me to toggle", "Hover me to delete"])
theme = ReactiveTodo::Theme.new(u: 8, text: 16, title: 24)

host = Clayrb::Reactive::Web.run("#app", root: ReactiveTodo::App, props: { theme: theme, store: store },
                                         background: "#1e1e2e")
host.window.focus
