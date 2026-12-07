# frozen_string_literal: true

# Records raylib calls instead of drawing, so renderer logic is testable
# without a window or GPU. Raylib's struct classes are plain FFI and work
# without the shared library loaded.
class RecordingBackend
  attr_reader :calls

  def initialize = @calls = []

  def GetFontDefault = :default_font # rubocop:disable Naming/MethodName

  def MeasureTextEx(font, text, size, spacing) # rubocop:disable Naming/MethodName
    @calls << [:MeasureTextEx, font, text, size, spacing]
    Raylib::Vector2.create(text.length * size * 0.5, size)
  end

  def LoadFontEx(path, size, codepoints, count) # rubocop:disable Naming/MethodName
    @calls << [:LoadFontEx, path, size, codepoints, count]
    Raylib::Font.new
  end

  def method_missing(name, *args)
    return super unless name.match?(/\A[A-Z]/)

    @calls << [name, *args]
    nil
  end

  def respond_to_missing?(name, priv = false) = name.match?(/\A[A-Z]/) || super

  def names = @calls.map(&:first)
end
