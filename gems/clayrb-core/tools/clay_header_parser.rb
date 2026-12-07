# frozen_string_literal: true

require "open3"

module ClayrbGen
  # Parses the declarations in clay.h into a plain-data IR.
  #
  # Strategy: run the system C preprocessor over the header (so macros like
  # CLAY_PACKED_ENUM / CLAY__WRAPPER_STRUCT / CLAY_DLL_EXPORT are expanded),
  # keep only the lines that originate from clay.h itself (using the
  # preprocessor's line markers), then parse the small, regular subset of C
  # that clay's public header uses: typedef'd structs/unions/enums and
  # function prototypes. No libclang needed - just `cc`.
  class HeaderParser
    Type = Struct.new(:base, :pointer, :const, keyword_init: true) do
      def to_h = { base: base, pointer: pointer, const: const }
    end

    PRIMITIVES = %w[
      void bool _Bool char float double int unsigned signed short long
      int8_t uint8_t int16_t uint16_t int32_t uint32_t int64_t uint64_t
      size_t uintptr_t intptr_t
    ].freeze

    def self.preprocess(header_path, cc: ENV.fetch("CC", "cc"))
      dir = File.dirname(File.expand_path(header_path))
      name = File.basename(header_path)
      cmd = [cc, "-E", "-std=c99", "-DCLAY_DISABLE_SIMD", "-I", dir, "-x", "c", "-"]
      out, err, status = Open3.capture3(*cmd, stdin_data: %(#include "#{name}"\n))
      raise "preprocessor failed (#{cmd.join(' ')}):\n#{err}" unless status.success?

      keep = false
      out.each_line.filter_map do |line|
        if (m = line.match(/^# \d+ "([^"]*)"/))
          keep = File.basename(m[1]) == name
          next
        end
        line if keep
      end.join
    end

    def initialize(source)
      @tokens = tokenize(source)
      @pos = 0
      @enums = []
      @records = [] # structs and unions
      @opaque = []
      @functions = []
    end

    def parse
      until eof?
        case peek
        when "typedef" then parse_typedef
        when "static", "extern" then skip_declaration
        when ";" then advance
        else parse_function
        end
      end
      { enums: @enums, records: @records, opaque: @opaque, functions: @functions }
    end

    private

    # --- tokens -------------------------------------------------------------

    def tokenize(src)
      src.scan(%r{[A-Za-z_]\w*|0[xX][0-9a-fA-F]+[uUlL]*|\d+(?:\.\d*)?[fFuUlL]*|\.\.\.|[{}()\[\];,*=]|\S})
    end

    def peek(offset = 0) = @tokens[@pos + offset]
    def eof? = @pos >= @tokens.length

    def advance
      tok = @tokens[@pos]
      @pos += 1
      tok
    end

    def expect(tok)
      got = advance
      raise ParseError, "expected #{tok.inspect}, got #{got.inspect} near #{context}" unless got == tok

      got
    end

    def context = @tokens[[@pos - 6, 0].max, 14].join(" ")

    class ParseError < StandardError; end

    def skip_attributes
      while peek == "__attribute__"
        advance
        skip_balanced("(", ")")
      end
    end

    def skip_balanced(open, close)
      expect(open)
      depth = 1
      while depth.positive?
        tok = advance
        raise ParseError, "unbalanced #{open}" if tok.nil?

        depth += 1 if tok == open
        depth -= 1 if tok == close
      end
    end

    # Skips `static ...;`, `extern ...;` and `static inline f(...) { ... }`.
    def skip_declaration
      depth = 0
      until eof?
        tok = advance
        case tok
        when "(" then depth += 1
        when ")" then depth -= 1
        when "{"
          @pos -= 1
          skip_balanced("{", "}")
          return
        when ";"
          return if depth.zero?
        end
      end
    end

    # Collects tokens up to the terminating `;` (or `}` at depth 0), exclusive.
    def collect_until_semicolon
      toks = []
      depth = 0
      loop do
        tok = advance
        raise ParseError, "unexpected EOF" if tok.nil?

        depth += 1 if tok == "(" || tok == "["
        depth -= 1 if tok == ")" || tok == "]"
        break if tok == ";" && depth.zero?

        toks << tok
      end
      toks
    end

    def split_top_level(toks, sep = ",")
      parts = [[]]
      depth = 0
      toks.each do |t|
        depth += 1 if t == "(" || t == "["
        depth -= 1 if t == ")" || t == "]"
        if t == sep && depth.zero?
          parts << []
        else
          parts.last << t
        end
      end
      parts.reject(&:empty?)
    end

    # --- typedefs -----------------------------------------------------------

    def parse_typedef
      expect("typedef")
      kind = peek
      unless %w[struct union enum].include?(kind)
        skip_declaration # plain alias typedefs: not used by clay's public API
        return
      end
      advance
      skip_attributes
      tag = peek =~ /\A[A-Za-z_]/ && peek(1) != ";" && peek != "{" ? advance : nil
      if peek != "{"
        # `typedef struct Clay_Context Clay_Context;` -> opaque type
        name = advance
        expect(";")
        @opaque << name
        return
      end

      body = kind == "enum" ? parse_enum_body : parse_record_body
      skip_attributes
      name = advance
      expect(";")
      if kind == "enum"
        @enums << { name: name, values: body }
      else
        @records << { name: name, tag: tag, kind: kind, fields: body }
      end
    end

    def parse_enum_body
      expect("{")
      values = []
      next_value = 0
      until peek == "}"
        name = advance
        if peek == "="
          advance
          expr = []
          expr << advance until peek == "," || peek == "}"
          next_value = Integer(expr.join.sub(/[uUlL]+\z/, ""))
        end
        values << { name: name, value: next_value }
        next_value += 1
        advance if peek == ","
      end
      expect("}")
      values
    end

    def parse_record_body
      expect("{")
      fields = []
      until peek == "}"
        if (peek == "union" || peek == "struct") && peek(1) == "{"
          kind = advance
          nested = parse_record_body
          names = split_top_level(collect_until_semicolon)
          names.each { |n| fields << { name: n.last, anonymous: { kind: kind, fields: nested } } }
        else
          fields.concat(parse_field_decl(collect_until_semicolon))
        end
      end
      expect("}")
      fields
    end

    def parse_field_decl(toks)
      if toks.include?("(")
        # function pointer: ret (*name)(args)
        star = toks.index("(")
        name = toks[star + 2]
        return [{ name: name, function_pointer: toks.join(" ") }]
      end

      declarators = split_top_level(toks)
      first = declarators.shift
      base_toks, first_decl = split_base_and_declarator(first)
      ([first_decl] + declarators).map do |decl|
        ptr = decl.count("*")
        array = decl.include?("[") ? decl[decl.index("[") + 1...decl.index("]")].join : nil
        name = decl.reject { |t| t == "*" }.first
        field = { name: name, type: build_type(base_toks, ptr).to_h }
        field[:array] = array if array
        field
      end
    end

    # `const char * chars` -> [["const","char"], ["*","chars"]]
    def split_base_and_declarator(toks)
      name_idx = toks.rindex { |t| t =~ /\A[A-Za-z_]\w*\z/ && !%w[const volatile].include?(t) }
      name_idx = toks.index("[") - 1 if toks.include?("[")
      decl_start = name_idx
      decl_start -= 1 while decl_start.positive? && toks[decl_start - 1] == "*"
      [toks[0...decl_start], toks[decl_start..]]
    end

    def build_type(base_toks, pointer)
      const = base_toks.include?("const")
      words = base_toks - %w[const volatile struct union enum]
      base = words.join(" ")
      base = "bool" if base == "_Bool"
      Type.new(base: base, pointer: pointer, const: const)
    end

    # --- functions ----------------------------------------------------------

    def parse_function
      toks = collect_until_semicolon
      open = toks.index("(")
      return if open.nil? # not a function (e.g. stray declaration)

      name = toks[open - 1]
      ret_toks = toks[0...(open - 1)]
      ret_ptr = ret_toks.count("*")
      ret = build_type(ret_toks.reject { |t| t == "*" }, ret_ptr)

      close = matching_paren(toks, open)
      param_toks = toks[(open + 1)...close]
      params = split_top_level(param_toks).filter_map.with_index do |p, i|
        next nil if p == ["void"]

        if p.include?("(")
          star = p.index("(")
          { name: p[star + 2] || "fn#{i}", function_pointer: p.join(" ") }
        else
          base, decl = split_base_and_declarator(p)
          { name: decl.reject { |t| t == "*" }.first, type: build_type(base, decl.count("*")).to_h }
        end
      end
      @functions << { name: name, return: ret.to_h, params: params }
    end

    def matching_paren(toks, open)
      depth = 0
      (open...toks.length).each do |i|
        depth += 1 if toks[i] == "("
        depth -= 1 if toks[i] == ")"
        return i if depth.zero?
      end
      raise ParseError, "unbalanced parens in #{toks.join(' ')}"
    end
  end
end
