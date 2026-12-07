# frozen_string_literal: true

require "minitest/autorun"
require_relative "../tools/clay_header_parser"
require_relative "../tools/c_emitter"
require_relative "../tools/doc_extractor"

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

  def test_doc_extractor_attaches_comments
    docs = ClayrbGen::DocExtractor.new(<<~C).extract
      // Section header -------------------
      // Explains Foo.
      typedef struct Foo {
          // Leading doc.
          float width, height;
          union {
              int a; // Trailing a.
          } size;
          int plain;
      } Foo;

      typedef CLAY_PACKED_ENUM {
          // First value.
          K_ONE,
          K_TWO,
      } Kind;

      // Does a thing.
      CLAY_DLL_EXPORT void Clay_Thing(int x);
      #ifdef CLAY_IMPLEMENTATION
      // Not part of the API docs.
      CLAY_DLL_EXPORT void Clay_Hidden(void);
    C
    assert_equal "Explains Foo.", docs[:types]["Foo"]
    assert_equal "Leading doc.", docs[:fields]["Foo.width"]
    assert_equal "Leading doc.", docs[:fields]["Foo.height"]
    assert_equal "Trailing a.", docs[:fields]["Foo.size.a"]
    refute docs[:fields].key?("Foo.plain")
    assert_equal "First value.", docs[:enum_values]["K_ONE"]
    assert_equal({ "Clay_Thing" => "Does a thing." }, docs[:functions])
  end

  def test_generated_yard_docs_cover_the_raw_api
    begin
      require "yard"
    rescue LoadError
      skip "yard not installed"
    end
    root = File.expand_path("..", __dir__)
    YARD::Registry.clear
    YARD::Logger.instance.level = YARD::Logger::ERROR
    YARD.parse([File.join(root, "ext/clayrb_core/clayrb_core.c"), File.join(root, "lib/**/*.rb")])
    raw = YARD::Registry.all(:method).select { |m| m.namespace.path == "Clayrb::Core::Raw" && m.scope == :class }
    undocumented = raw.select { |m| m.docstring.blank? }.map(&:name)
    assert_empty undocumented, "Raw functions without docs"
    assert_operator raw.size, :>=, 28

    decl = YARD::Registry.at("Clayrb::Core::Structs::ElementDeclaration")
    assert_includes decl.docstring.to_s, "**`background_color`**"
    assert_includes YARD::Registry.at("Clayrb::Core::Structs::FloatingElementConfig").docstring.to_s, "`:element_with_id`"
    assert_includes YARD::Registry.at("Clayrb::Core::LayoutDirection::LEFT_TO_RIGHT").docstring.to_s, "(Default)"
  ensure
    YARD::Registry.clear if defined?(YARD::Registry)
  end

  def test_checked_in_bindings_match_vendored_header
    out = `#{RbConfig.ruby} #{File.expand_path('../tools/generate.rb', __dir__)} --check 2>&1`
    assert $?.success?, "generated bindings are stale - run `rake generate`\n#{out}"
  end
end
