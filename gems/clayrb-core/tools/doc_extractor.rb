# frozen_string_literal: true

module ClayrbGen
  # Pulls clay's own `//` documentation out of the raw (un-preprocessed)
  # header and attaches it to the declaration that follows (or, for trailing
  # comments, the declaration on the same line).
  #
  # Returns plain data:
  #   types:       { "Clay_SizingAxis" => "Controls the sizing ..." }
  #   fields:      { "Clay_SizingAxis.type" => "...", "Clay_SizingAxis.size.minMax" => "..." }
  #   enum_values: { "CLAY_LEFT_TO_RIGHT" => "(Default) Lays out ..." }
  #   functions:   { "Clay_SetPointerState" => "Sets the state of ..." }
  #
  # Only the header-declarations part of clay.h is scanned (up to
  # CLAY_IMPLEMENTATION). The scan is line based, which suits clay's very
  # regular formatting; anything it can't attribute is simply left undocumented.
  class DocExtractor
    IDENT = /[A-Za-z_]\w*/

    def initialize(source)
      header_end = source.index(/^#ifdef CLAY_IMPLEMENTATION/) || source.length
      @lines = source[0...header_end].lines
      @types = {}
      @fields = {}
      @enum_values = {}
      @functions = {}
    end

    def extract
      pending = []
      stack = [] # open record bodies: { kind:, doc:, fields: [[path, doc]], prefix: [] }

      @lines.each do |raw|
        line = raw.strip
        if (c = line[%r{\A//\s?(.*)\z}, 1])
          pending << c unless divider?(c)
          next
        end
        if line.empty? || line.start_with?("#")
          pending.clear
          next
        end

        code, trailing = split_trailing(line)
        doc = join(pending, trailing)
        pending.clear

        if stack.empty?
          handle_top_level(code, doc, stack)
        else
          handle_body(code, doc, stack)
        end
      end
      { types: @types, fields: @fields, enum_values: @enum_values, functions: @functions }
    end

    private

    # "// Public API functions -----" style section headers aren't docs.
    def divider?(comment) = comment.match?(/-{5,}\s*\z/)

    def split_trailing(line)
      idx = line.index("//")
      return [line, nil] unless idx && !line[0...idx].count('"').odd?

      [line[0...idx].strip, line[(idx + 2)..].strip]
    end

    def join(pending, trailing)
      parts = pending.dup
      parts << trailing if trailing && !trailing.empty?
      text = parts.join("\n").strip
      text.empty? ? nil : text
    end

    def handle_top_level(code, doc, stack)
      if code.match?(/\Atypedef\s+(struct|union|enum|CLAY_PACKED_ENUM)\b/) && !code.end_with?(";")
        kind = code[/\b(struct|union|enum|CLAY_PACKED_ENUM)\b/] == "CLAY_PACKED_ENUM" ? "enum" : code[/\b(struct|union|enum)\b/]
        stack << { kind: kind, doc: doc, fields: [], prefix: [] }
      elsif (name = code[/\ACLAY_DLL_EXPORT\s+.*?\b(#{IDENT})\s*\(/, 1])
        @functions[name] = doc if doc
      end
    end

    def handle_body(code, doc, stack)
      rec = stack.last
      case code
      when /\A\{\z/
        nil
      when /\A(union|struct)\s*\{\z/
        rec[:prefix] << { doc: doc, fields: [] }
      when /\A\}\s*(#{IDENT})?\s*;\z/
        name = Regexp.last_match(1)
        if rec[:prefix].any?
          nested = rec[:prefix].pop
          target = rec[:prefix].any? ? rec[:prefix].last[:fields] : rec[:fields]
          target << [name, nested[:doc]] if name
          nested[:fields].each { |f, d| target << ["#{name}.#{f}", d] }
        else
          stack.pop
          @types[name] = rec[:doc] if rec[:doc]
          rec[:fields].each { |f, d| @fields["#{name}.#{f}"] = d if d }
        end
      else
        if rec[:kind] == "enum"
          const = code[/\A(#{IDENT})/, 1]
          @enum_values[const] = doc if const && doc
        else
          target = rec[:prefix].any? ? rec[:prefix].last[:fields] : rec[:fields]
          field_names(code).each { |n| target << [n, doc] }
        end
      end
    end

    # `float width, height;` -> [width, height]; `void (*fn)(...)` -> [fn]
    def field_names(code)
      return [code[/\(\s*\*\s*(#{IDENT})\s*\)/, 1]].compact if code.include?("(")

      decl = code.chomp(";").sub(/\[.*\]/, "")
      decl.split(",").map { |part| part[/(#{IDENT})\s*\z/, 1] }.compact
    end
  end
end
