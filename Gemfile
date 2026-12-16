# frozen_string_literal: true

# Monorepo workspace: every gem is used from its local path so changes in one
# are picked up immediately by the others, the examples and integration tests.
source "https://rubygems.org"

gem "clayrb-core", path: "gems/clayrb-core"
gem "clayrb", path: "gems/clayrb"
gem "clayrb-terminal", path: "gems/clayrb-terminal"
gem "clayrb-signals", path: "gems/clayrb-signals"
gem "clayrb-reactive", path: "gems/clayrb-reactive"
gem "clayrb-web", path: "gems/clayrb-web"

group :raylib do
  gem "clayrb-raylib", path: "gems/clayrb-raylib"
end

group :development do
  gem "minitest", "~> 5.25"
  gem "rake", "~> 13.0"
  gem "rake-compiler", "~> 1.2"
  gem "stackprof", "~> 0.2", require: false
  gem "yard", "~> 0.9", require: false
  gem "webrick", require: false # for `yard server` (rake docs:serve)
  gem "kramdown", "~> 2.4", require: false
end
