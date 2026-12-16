# frozen_string_literal: true

require_relative "test_helper"

class KeysTest < Minitest::Test
  K = Clayrb::Web::Keys

  def test_named_keys
    assert_equal [:key, :enter, []], K.classify("Enter")
    assert_equal [:key, :up, [:shift]], K.classify("ArrowUp", shift: true)
    assert_equal [:key, :f5, []], K.classify("F5")
    assert_equal [:key, :tab, %i[shift ctrl]], K.classify("Tab", shift: true, ctrl: true)
  end

  def test_printable_keys_are_text
    assert_equal [:text, "a"], K.classify("a")
    assert_equal [:text, "A"], K.classify("A", shift: true)
    assert_equal [:text, " "], K.classify(" ")
    assert_equal [:text, "é"], K.classify("é")
  end

  def test_ctrl_and_alt_letters_are_keys
    assert_equal [:key, :c, [:ctrl]], K.classify("c", ctrl: true)
    assert_equal [:key, :s, %i[shift ctrl]], K.classify("S", shift: true, ctrl: true)
    assert_equal [:key, :"1", [:alt]], K.classify("1", alt: true)
    assert_nil K.classify("/", ctrl: true)
  end

  def test_ignored
    assert_nil K.classify("Shift", shift: true)
    assert_nil K.classify("Dead")
    assert_nil K.classify("c", meta: true)
  end

  def test_prevent_default
    assert K.prevent_default?([:key, :tab, []])
    refute K.prevent_default?([:text, " "])
    refute K.prevent_default?([:key, :f5, []])
    refute K.prevent_default?([:key, :c, [:ctrl]])
    refute K.prevent_default?(nil)
  end
end
