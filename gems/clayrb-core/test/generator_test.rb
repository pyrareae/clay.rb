# frozen_string_literal: true

require "minitest/autorun"
require_relative "../tools/clay_header_parser"
require_relative "../tools/c_emitter"

# Tests the binding generator on small C snippets (no compiler involved for
# parsing) and checks the checked-in output is up to date with clay.h.
class GeneratorTest < Minitest::Test
  def parse(src) = ClayrbGen::HeaderParser.new(src).parse

  def test_parses_packed_enum_with_explicit_values
    ir = parse("typedef enum __attribute__((__packed__)) { A_ONE, A_TWO = 5, A_THREE, } Thing;")
    assert_equal [{ name: "A_ONE", value: 0 }, { name: "A_TWO", value: 5 }, { name: "A_THREE", value: 6 }],
                 ir[:enums].first[:values]
  end

  def test_parses_struct_with_multi_declarators_pointers_and_anonymous_union
    ir = parse(<<~C)
      typedef struct Foo {
          float width, height;
          const char *chars;
          union { int a; float b; } size;
          void (*cb)(int x);
      } Foo;
    C
    fields = ir[:records].first[:fields]
    assert_equal %w[width height chars size cb], fields.map { |f| f[:name] }
    assert_equal({ base: "char", pointer: 1, const: true }, fields[2][:type])
    assert_equal %w[a b], fields[3][:anonymous][:fields].map { |f| f[:name] }
    assert fields[4][:function_pointer]
  end

  def test_parses_functions_and_skips_static_inline_bodies
    ir = parse(<<~C)
      static int latch;
      static inline void helper(void) { (void) latch; }
      typedef struct Ctx Ctx;
      Ctx* Make(int n, const Foo config);
      void OnThing(void (*fn)(int id, void *ud), void *ud);
    C
    assert_equal ["Ctx"], ir[:opaque]
    make, on_thing = ir[:functions]
    assert_equal({ base: "Ctx", pointer: 1, const: false }, make[:return])
    assert_equal %w[n config], make[:params].map { |p| p[:name] }
    assert on_thing[:params].first[:function_pointer]
  end

  def test_enum_ruby_names_strip_common_prefix
    emitter = ClayrbGen::CEmitter.new({ enums: [], records: [], functions: [] }, source_label: "t", clay_version: "t")
    names = emitter.enum_ruby_names(values: [{ name: "CLAY_POINTER_DATA_PRESSED_THIS_FRAME" },
                                             { name: "CLAY_POINTER_DATA_PRESSED" },
                                             { name: "CLAY_POINTER_DATA_RELEASED" }])
    assert_equal %w[pressed_this_frame pressed released], names
  end

  def test_snake_case
    assert_equal "z_index", ClayrbGen::Overrides.snake("zIndex")
    assert_equal "get_element_id_with_index", ClayrbGen::Overrides.ruby_function_name("Clay_GetElementIdWithIndex")
    assert_equal "open_element", ClayrbGen::Overrides.ruby_function_name("Clay__OpenElement")
  end

  def test_checked_in_bindings_match_vendored_header
    out = `#{RbConfig.ruby} #{File.expand_path('../tools/generate.rb', __dir__)} --check 2>&1`
    assert $?.success?, "generated bindings are stale - run `rake generate`\n#{out}"
  end
end
