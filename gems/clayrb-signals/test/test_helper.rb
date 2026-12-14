# frozen_string_literal: true

require "minitest/autorun"
require "clayrb/signals"

class SignalsTest < Minitest::Test
  include Clayrb::Signals::Methods

  S = Clayrb::Signals

  def teardown
    S::Runtime.reset!
  end
end
