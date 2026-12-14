# frozen_string_literal: true

require_relative "overrides"

module ClayrbGen
  # Emits a documentation-only Ruby file (lib/clayrb/core/generated_api_docs.rb)
  # that YARD reads to document the C extension: every Raw function, every
  # Structs class (with its Hash keys) and every enum module - using clay's own
  # comments from clay.h, translated to the Ruby names.
  class YardEmitter
    def initialize(ir, docs, c_emitter, clay_version:)
      @ir = ir
      @docs = docs
      @c = c_emitter
      @clay_version = clay_version
      @enums = ir[:enums].to_h { |e| [e[:name], e] }
      @records = ir[:records].reject { |r| Overrides.skip_record?(r[:name]) }.to_h { |r| [r[:name], r] }
      @const_symbols = {}
      @enums.each_value do |e|
        e[:values].zip(@c.enum_ruby_names(e)).each { |v, rname| @const_symbols[v[:name]] = rname }
      end
    end

    def generate
      out = +<<~RUBY
        # frozen_string_literal: true

        # GENERATED FILE - DO NOT EDIT.
        # Produced by gems/clayrb-core/tools/generate.rb from vendor/clay.h (#{@clay_version}).
        # Descriptions are clay's own documentation, with C names translated to
        # their Ruby equivalents.
        #
        # This file only carries YARD documentation for the C extension. It is
        # never loaded: the real implementations live in ext/clayrb_core.
        # (YARD reads it statically; the guard stops it running if required.)
        return unless Object.const_defined?(:YARD)

        module Clayrb
          module Core
      RUBY
      out << indent(raw_module, 4)
      out << "\n" << indent(structs_module, 4)
      @enums.each_value { |e| out << "\n" << indent(enum_module(e), 4) }
      out << "  end\nend\n"
    end

    private

    # ------------------------------------------------------------------ Raw

    def raw_module
      out = +comment(<<~DOC)
        One module function per clay function, named in snake_case
        (`Clay_SetPointerState` -> `set_pointer_state`, `Clay__OpenElement` ->
        `open_element`). Most are generated from clay.h.

        Arguments convert from Ruby automatically: structs are Hashes with
        snake_case keys (or precompiled {Structs} objects; all-number structs
        also take an Array or a single Numeric), enums are Symbols, strings are
        Strings. Unknown keys, bad enum values and out-of-range integers raise
        `ArgumentError`/`RangeError`.

        Every function needs a current {Context}; element functions also need
        to run between {begin_layout} and {end_layout}, while input and
        frame-setup functions ({set_pointer_state}, {update_scroll_containers},
        {set_layout_dimensions}, {reset_measure_text_cache},
        {set_scroll_position}, {get_scroll_container_data}) must run outside
        one. Calls in the wrong state raise {LayoutStateError} instead of
        crashing clay or returning half-built data.

        @example One frame with the raw API
          ctx = Clayrb::Core::Context.new(width: 80, height: 24, measure_text: ->(t, _) { [t.size, 1] })
          Raw = Clayrb::Core::Raw
          Raw.begin_layout
          Raw.open_element
          Raw.configure_open_element(layout: { padding: 1 }, background_color: [30, 30, 46, 255])
          Raw.open_text_element("hello", text_color: [255, 255, 255, 255])
          Raw.close_element
          commands = Raw.end_layout
        @see Context#layout
      DOC
      out << "module Raw\n"
      methods = generated_function_docs + manual_function_docs
      methods.sort_by { |m| m[:name] }.each { |m| out << indent(method_doc(m), 2) << "\n" }
      out << "end\n"
    end

    def generated_function_docs
      @ir[:functions].filter_map do |fn|
        next if Overrides::MANUAL_FUNCTIONS.include?(fn[:name])
        next if fn[:params].any? { |p| p[:function_pointer] }

        rname = Overrides.ruby_function_name(fn[:name])
        extra = Overrides::FUNCTION_DOCS[fn[:name]]
        {
          name: rname,
          doc: [rubyize(@docs[:functions][fn[:name]]), extra].compact.join("\n\n"),
          params: fn[:params].map do |p|
            { name: Overrides.snake(p[:name]), types: param_types(p[:type]), desc: type_desc(p[:type]) }
          end,
          returns: return_doc(fn[:return]),
          c: c_signature(fn),
          state: state_note(fn[:name])
        }
      end
    end

    def manual_function_docs
      Overrides::MANUAL_FUNCTION_DOCS.map do |rname, d|
        clay_doc = d[:c] && rubyize(@docs[:functions][d[:c]])
        d.merge(name: rname, doc: [d[:doc], clay_doc && "From clay: #{clay_doc}"].compact.join("\n\n"))
      end
    end

    def method_doc(m)
      sig = m[:params].map { |p| p[:signature] || p[:name] }.join(", ")
      body = +""
      body << "#{m[:doc]}\n" unless m[:doc].to_s.empty?
      body << "\n#{m[:state]}\n" if m[:state]
      m[:params].each { |p| body << "@param #{p[:name]} [#{p[:types]}] #{p[:desc]}\n" }
      ret_types, ret_desc = m[:returns]
      body << "@return [#{ret_types}] #{ret_desc}".rstrip << "\n"
      Array(m[:raises]).each { |r| body << "@raise #{r}\n" }
      body << "@note C: `#{m[:c]}`\n" if m[:c]
      "#{comment(body)}def self.#{m[:name]}(#{sig}); end\n"
    end

    def state_note(cname)
      if Overrides::REQUIRES_LAYOUT.include?(cname)
        "Only valid between {begin_layout} and {end_layout}."
      elsif Overrides::OUTSIDE_LAYOUT.include?(cname)
        Overrides::OUTSIDE_LAYOUT_NOTE
      elsif Overrides::CONTEXT_FREE.include?(cname)
        "Works without a current {Context}."
      end
    end

    def c_signature(fn)
      params = fn[:params].map { |p| "#{ctype(p[:type])} #{p[:name]}" }
      "#{ctype(fn[:return])} #{fn[:name]}(#{params.empty? ? 'void' : params.join(', ')})"
    end

    def ctype(t) = (t[:const] ? "const " : "") + t[:base] + ("*" * t[:pointer])

    # ------------------------------------------------------------- Structs

    def structs_module
      out = +comment(<<~DOC)
        Precompiled clay structs: one class per clay struct type.

        Every place clayrb takes a struct as a Hash also accepts the matching
        `Structs` object. `Structs::Foo.new(hash)` validates and converts the Hash
        to the C struct once; passing it to clay afterwards is a memcpy. The
        object owns copies of its strings and keeps referenced Ruby objects
        alive, so it can be reused every frame. Instances are frozen.

        Each class documents the Hash keys it accepts. Keys are optional:
        omitted keys (and `nil` values) leave the field zeroed, which for enums
        means their first value - usually clay's default.

        @example
          CARD = Clayrb::Core::Structs::ElementDeclaration.new(layout: { padding: 8 }, corner_radius: 4)
          Raw.configure_open_element(CARD)
          Raw.configure_open_element_with(CARD, background_color: [255, 0, 0, 255])
        @see Clayrb::Core::Struct
      DOC
      out << "module Structs\n"
      @records.each_value do |rec|
        next unless @c.precompilable?(rec)

        out << indent(struct_class(rec), 2) << "\n"
      end
      out << "end\n"
    end

    def struct_class(rec)
      name = rec[:name]
      doc = +""
      type_doc = rubyize(@docs[:types][name]) || Overrides::TYPE_DOCS[name]
      doc << "#{type_doc}\n\n" if type_doc
      doc << "C type: `#{name}`."
      if @c.scalar_record?(rec)
        fields = rec[:fields].map { |f| Overrides.snake(f[:name]) }
        doc << " Also accepts an Array of up to #{fields.length} values in field order " \
               "(`[#{fields.join(', ')}]`) or a single Numeric for every field."
      end
      doc << "\n\n## Keys\n\n"
      doc << key_list(rec[:fields], name, name, 0)
      "#{comment(doc)}class #{Overrides.ruby_enum_module(name)} < Clayrb::Core::Struct; end\n"
    end

    def key_list(fields, rec_name, path, depth)
      pad = "  " * depth
      fields.map do |f|
        key = Overrides.snake(f[:name])
        fdoc = rubyize(@docs[:fields]["#{path}.#{f[:name]}"])
        if fdoc # keep continuation lines inside the list item; enum listings become a sub-list
          fdoc = fdoc.lines.map(&:chomp).each_with_index.map do |l, i|
            next l if i.zero?

            l.start_with?("`:") ? "\n#{pad}  - #{l}" : "\n#{pad}  #{l}"
          end.join
        end
        if f[:anonymous]
          head = "#{pad}- **`#{key}`** (Hash) - set exactly one of:"
          head << " #{fdoc}" if fdoc
          "#{head}\n#{key_list(f[:anonymous][:fields], rec_name, "#{path}.#{f[:name]}", depth + 1)}"
        elsif f[:function_pointer]
          "#{pad}- **`#{key}`** - (C callback, not settable from Ruby)#{" #{fdoc}" if fdoc}\n"
        else
          note = settable?(f[:type]) ? "" : " *(output only)*"
          desc = [type_desc(f[:type]), fdoc].compact.reject(&:empty?).join(". ")
          "#{pad}- **`#{key}`** (#{param_types(f[:type])})#{note}#{" - #{desc}" unless desc.empty?}\n"
        end
      end.join
    end

    def settable?(type)
      !@c.from_ruby_stmt(type, "x", "v", "").nil?
    end

    # ---------------------------------------------------------------- enums

    def enum_module(enum)
      name = enum[:name]
      rmod = Overrides.ruby_enum_module(name)
      names = @c.enum_ruby_names(enum)
      doc = +""
      type_doc = rubyize(@docs[:types][name])
      doc << "#{type_doc}\n\n" if type_doc
      doc << "C enum: `#{name}`. Wherever this enum is accepted, pass the Symbol " \
             "(#{names.map { |n| "`:#{n}`" }.join(', ')}) or the Integer constant below. " \
             "Values clay returns come back as Symbols."
      out = +"#{comment(doc)}module #{rmod}\n"
      enum[:values].zip(names).each do |v, rname|
        vdoc = rubyize(@docs[:enum_values][v[:name]])
        out << indent(comment(["`:#{rname}` (`#{v[:name]}`)", vdoc].compact.join(" - ")), 2)
        out << "  #{rname.upcase} = #{v[:value]}\n"
      end
      out << indent(comment("Symbol => Integer for every value, e.g. `#{rmod}::VALUES[:#{names.first}]`."), 2)
      out << "  VALUES = {#{enum[:values].zip(names).map { |v, n| " #{n}: #{v[:value]}" }.join(',')} }.freeze\n"
      out << "end\n"
    end

    # ---------------------------------------------------------- type words

    def param_types(type)
      base = type[:base]
      case @c.kind_of(type)
      when :float then "Numeric"
      when :bool then "Boolean"
      when :int then "Integer"
      when :enum then "Symbol, Integer"
      when :custom then base == "Clay_String" ? "String, Symbol" : "String"
      when :union then "Hash"
      when :record
        rb = Overrides.ruby_enum_module(base)
        extra = @c.scalar_record?(@records[base]) ? ", Array, Numeric" : ""
        "Hash, Structs::#{rb}#{extra}"
      when :record_ptr then "Hash"
      when :ptr then "Object"
      else "Object"
      end
    end

    def type_desc(type)
      base = type[:base]
      case @c.kind_of(type)
      when :int
        lo, hi = CEmitter::INT_RANGES[base]
        lo && hi ? "#{lo}..#{hi}" : nil
      when :enum
        names = @c.enum_ruby_names(@enums[base])
        "one of #{names.map { |n| "`:#{n}`" }.join(', ')} (see {#{Overrides.ruby_enum_module(base)}})"
      when :union
        members = @records[base][:fields].map do |m|
          "`#{Overrides.snake(m[:name])}` ({Structs::#{Overrides.ruby_enum_module(m[:type][:base])}})"
        end
        "a Hash with exactly one key: #{members.join(', ')}"
      when :record, :record_ptr
        "see {Structs::#{Overrides.ruby_enum_module(base)}}"
      when :ptr then "any Ruby object; passed through clay unchanged"
      end
    end

    def return_doc(type)
      return ["void", nil] if type[:base] == "void" && type[:pointer].zero?

      case @c.kind_of(type)
      when :record then ["Hash", "shaped like {Structs::#{Overrides.ruby_enum_module(type[:base])}}"]
      when :custom then ["String, nil", nil]
      when :enum then ["Symbol", type_desc(type)]
      when :bool then ["Boolean", nil]
      when :int then ["Integer", nil]
      when :float then ["Float", nil]
      else ["Object", nil]
      end
    end

    # ------------------------------------------------------------- helpers

    # Translate C-isms in clay's comments to what a Ruby caller writes.
    def rubyize(text)
      return nil if text.nil?

      # clay's comments embed a couple of (malformed) <img> diagrams: make them links
      t = text.gsub(/<img src=["\u201d]?(\S+?)["\u201d]?\s*\/?>/) { "[diagram](#{Regexp.last_match(1)})" }
      t = t.gsub(/\bCLAY_IDI?\("([^"]*)"(?:,\s*(\w+))?\)/) do
        "`Raw.hash_string(\"#{Regexp.last_match(1)}\", #{Regexp.last_match(2) || 0}, 0)`"
      end
      t = t.gsub(/\b(CLAY_[A-Z0-9_]+)\b/) do
        const = Regexp.last_match(1)
        sym = @const_symbols[const]
        sym ? "`:#{sym}`" : "`#{const}`"
      end
      t = t.gsub(/(?<![\w`])\.([a-z]+[A-Z]\w*)/) { "`#{Overrides.snake(Regexp.last_match(1))}`" }
      t = t.gsub(/(?<![\w`])\.([a-z]+)\b(?=\s*[=(]|\s+field|\s+fields)/) { "`#{Regexp.last_match(1)}`" }
      t.gsub(/(?<![\w`])(Clay_\w+(?:\(\))?)/) do
        word = Regexp.last_match(1)
        fn = word.delete_suffix("()")
        if @records.key?(word) && @c.precompilable?(@records[word])
          "{Structs::#{Overrides.ruby_enum_module(word)}}"
        elsif @enums.key?(word)
          "{#{Overrides.ruby_enum_module(word)}}"
        elsif Overrides::FUNCTION_EQUIVALENTS.key?(fn)
          Overrides::FUNCTION_EQUIVALENTS[fn]
        elsif bound_functions.include?(fn)
          "{Raw.#{Overrides.ruby_function_name(fn)}}"
        else
          "`#{word}`"
        end
      end
    end

    # C functions callable through Raw (generated or hand-bound).
    def bound_functions
      @bound_functions ||= begin
        generated = @ir[:functions].reject { |f| Overrides::MANUAL_FUNCTIONS.include?(f[:name]) }.map { |f| f[:name] }
        manual = Overrides::MANUAL_FUNCTION_DOCS.values.filter_map { |d| d[:c] }
        generated + manual
      end
    end

    def comment(text)
      text.rstrip.lines.map { |l| "# #{l.rstrip}".rstrip + "\n" }.join
    end

    def indent(text, n)
      pad = " " * n
      text.lines.map { |l| l == "\n" ? l : pad + l }.join
    end
  end
end
