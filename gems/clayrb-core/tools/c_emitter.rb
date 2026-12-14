# frozen_string_literal: true

require "set"
require_relative "overrides"

module ClayrbGen
  # Turns the parsed clay.h IR into C source for the Ruby extension:
  #   * Hash/Array <-> struct converters for every record
  #   * Symbol <-> enum converters, plus Ruby modules exposing enum values
  #   * Clayrb::Core::Raw module functions wrapping each bindable clay function
  class CEmitter
    INT_RANGES = {
      "int8_t" => [-128, 127], "uint8_t" => [0, 255],
      "int16_t" => [-32_768, 32_767], "uint16_t" => [0, 65_535],
      "int32_t" => [-2_147_483_648, 2_147_483_647], "uint32_t" => [0, 4_294_967_295],
      "int" => [-2_147_483_648, 2_147_483_647],
      "int64_t" => [nil, nil], "uint64_t" => [0, nil],
      "size_t" => [0, nil], "uintptr_t" => [0, nil], "intptr_t" => [nil, nil]
    }.freeze
    FLOATS = %w[float double].freeze

    attr_reader :report

    def initialize(ir, source_label:, clay_version:)
      @ir = ir
      @source_label = source_label
      @clay_version = clay_version
      @enums = ir[:enums].to_h { |e| [e[:name], e] }
      @records = ir[:records].reject { |r| Overrides.skip_record?(r[:name]) }.to_h { |r| [r[:name], r] }
      @symbols = Set.new
      @report = []
    end

    def generate
      body = +""
      body << emit_enums
      body << emit_record_converters
      functions, defs = emit_functions
      body << functions

      {
        "generated_bindings.h" => emit_header,
        "generated_bindings.c" => emit_source(body, defs)
      }
    end

    # ---------------------------------------------------------------- helpers

    def banner
      <<~C
        /*
         * GENERATED FILE - DO NOT EDIT.
         * Produced by gems/clayrb-core/tools/generate.rb from #{@source_label}.
         * Change tools/overrides.rb or the generator and re-run `rake generate`.
         */
      C
    end

    def sym(name)
      @symbols << name
      "clayrb_sym_#{name}"
    end

    def snake(name) = Overrides.snake(name)

    def kind_of(type)
      base = type[:base]
      if type[:pointer].zero?
        return :float if FLOATS.include?(base)
        return :bool if base == "bool"
        return :int if INT_RANGES.key?(base)
        return :enum if @enums.key?(base)
        return :custom if Overrides::CUSTOM_RECORDS.key?(base)
        return :union if @records.key?(base) && @records[base][:kind] == "union"
        return :record if @records.key?(base)
      elsif type[:pointer] == 1
        return :ptr if base == "void"
        return :record_ptr if @records.key?(base) && @records[base][:kind] == "struct"
      end
      :unsupported
    end

    # Structs that get a Clayrb::Core::Structs class (convert once, reuse).
    def precompilable?(rec)
      rec[:kind] == "struct" && !Overrides::CUSTOM_RECORDS.key?(rec[:name])
    end

    def precompiled_records = @records.values.select { |r| precompilable?(r) }

    # Does converting this record allocate strings or reference Ruby objects
    # (so a precompiled copy must own memory / keep objects alive)?
    def has_refs?(fields, seen = Set.new)
      fields.any? do |f|
        next has_refs?(f[:anonymous][:fields], seen) if f[:anonymous]
        next false unless f[:type]

        case kind_of(f[:type])
        when :ptr then true
        when :custom then !Overrides::CUSTOM_RECORDS[f[:type][:base]][:from].nil?
        when :record, :union
          base = f[:type][:base]
          !seen.include?(base) && has_refs?(@records[base][:fields], seen | [base])
        else false
        end
      end
    end

    def scalar_record?(rec)
      rec[:fields].all? { |f| f[:type] && !f[:array] && %i[float int].include?(kind_of(f[:type])) }
    end

    def ctype(type) = type[:base] + ("*" * type[:pointer])

    # C statement assigning Ruby VALUE `val` to lvalue `lv`, or nil if unsupported.
    def from_ruby_stmt(type, lv, val, what)
      base = type[:base]
      case kind_of(type)
      when :float then "#{lv} = (#{base})NUM2DBL(#{val});"
      when :bool then "#{lv} = RTEST(#{val});"
      when :int
        lo, hi = INT_RANGES[base]
        if lo.nil? || lo.negative?
          "#{lv} = (#{base})clayrb_num_to_ll(#{val}, #{lo ? "#{lo}LL" : 'LLONG_MIN'}, #{hi ? "#{hi}LL" : 'LLONG_MAX'}, \"#{what}\");"
        else
          "#{lv} = (#{base})clayrb_num_to_ull(#{val}, #{hi ? "#{hi}ULL" : 'ULLONG_MAX'}, \"#{what}\");"
        end
      when :enum then "#{lv} = (#{base})clayrb_enum_from_ruby_#{base}(#{val});"
      when :custom
        fn = Overrides::CUSTOM_RECORDS[base][:from]
        fn && "#{lv} = #{fn}(#{val});"
      when :record, :union then "clayrb_from_ruby_#{base}(#{val}, &#{lv});"
      when :ptr then "#{lv} = clayrb_ptr_from_ruby(#{val});"
      end
    end

    # C expression converting rvalue `rv` to a Ruby VALUE, or nil if unsupported.
    def to_ruby_expr(type, rv)
      base = type[:base]
      case kind_of(type)
      when :float then "DBL2NUM((double)#{rv})"
      when :bool then "(#{rv} ? Qtrue : Qfalse)"
      when :int
        lo, = INT_RANGES[base]
        lo.nil? || lo.negative? ? "LL2NUM((long long)#{rv})" : "ULL2NUM((unsigned long long)#{rv})"
      when :enum then "clayrb_enum_to_ruby_#{base}((int)#{rv})"
      when :custom
        fn = Overrides::CUSTOM_RECORDS[base][:to]
        fn && "#{fn}(#{rv})"
      when :record then "clayrb_to_ruby_#{base}(&#{rv})"
      when :record_ptr then "(#{rv} ? clayrb_to_ruby_#{base}(#{rv}) : Qnil)"
      when :ptr then "clayrb_ptr_to_ruby(#{rv})"
      end
    end

    # ------------------------------------------------------------------ enums

    def enum_ruby_names(enum)
      parts = enum[:values].map { |v| v[:name].split("_").reject(&:empty?) }
      min = parts.map(&:length).min
      common = 0
      common += 1 while common < min - 1 && parts.all? { |p| p[common] == parts[0][common] }
      parts.map { |p| p[common..].join("_").downcase }
    end

    def emit_enums
      out = +""
      @enums.each_value do |enum|
        name = enum[:name]
        names = enum_ruby_names(enum)
        enum[:ruby_names] = names
        valid = names.join(", ")

        out << "int clayrb_enum_from_ruby_#{name}(VALUE v) {\n"
        out << "    if (RB_INTEGER_TYPE_P(v)) {\n"
        out << "        switch (NUM2INT(v)) {\n"
        enum[:values].each { |val| out << "            case #{val[:name]}:\n" }
        out << "                return NUM2INT(v);\n"
        out << "        }\n"
        out << "    } else if (RB_SYMBOL_P(v)) {\n"
        enum[:values].zip(names).each do |val, rname|
          out << "        if (v == #{sym(rname)}) return #{val[:name]};\n"
        end
        out << "    }\n"
        out << "    clayrb_raise_bad_enum(v, \"#{Overrides.ruby_enum_module(name)}\", \"#{valid}\");\n"
        out << "    return 0;\n}\n\n"

        out << "VALUE clayrb_enum_to_ruby_#{name}(int v) {\n    switch (v) {\n"
        enum[:values].zip(names).each do |val, rname|
          out << "        case #{val[:name]}: return #{sym(rname)};\n"
        end
        out << "        default: return INT2NUM(v);\n    }\n}\n\n"
      end
      out
    end

    # ---------------------------------------------------------------- records

    def emit_record_converters
      out = +""
      @records.each_value do |rec|
        next if Overrides::CUSTOM_RECORDS.key?(rec[:name])

        out << emit_from_ruby(rec)
        out << emit_to_ruby(rec) if rec[:kind] == "struct"
      end
      out
    end

    def emit_from_ruby(rec)
      name = rec[:name]
      out = +"void clayrb_from_ruby_#{name}(VALUE v, #{name} *out) {\n"
      if precompilable?(rec)
        out << "    if (RB_TYPE_P(v, T_DATA)) {\n"
        out << "        const void *pre = clayrb_precompiled_data(v, CLAYRB_REC_#{name});\n"
        out << "        memcpy(out, pre, sizeof(*out));\n"
        out << "        return;\n    }\n"
      end
      if scalar_record?(rec)
        fields = rec[:fields]
        out << "    if (RB_TYPE_P(v, T_ARRAY)) {\n"
        out << "        long n = RARRAY_LEN(v);\n"
        out << "        if (n > #{fields.length}) rb_raise(rb_eArgError, \"#{name} takes at most #{fields.length} values (#{fields.map { |f| snake(f[:name]) }.join(', ')}), got %ld\", n);\n"
        fields.each_with_index do |f, i|
          out << "        if (n > #{i}) #{from_ruby_stmt(f[:type], "out->#{f[:name]}", "rb_ary_entry(v, #{i})", "#{name}.#{f[:name]}")}\n"
        end
        out << "        return;\n    }\n"
        out << "    if (RB_INTEGER_TYPE_P(v) || RB_FLOAT_TYPE_P(v)) {\n"
        fields.each do |f|
          out << "        #{from_ruby_stmt(f[:type], "out->#{f[:name]}", 'v', "#{name}.#{f[:name]}")}\n"
        end
        out << "        return;\n    }\n"
      end
      out << emit_hash_fields(rec[:fields], "out->", "v", 0, name, "    ")
      out << "}\n\n"
    end

    def emit_hash_fields(fields, owner, hash, depth, label, ind)
      f_var = "f#{depth}"
      m_var = "matched#{depth}"
      out = +""
      out << "#{ind}if (!RB_TYPE_P(#{hash}, T_HASH)) clayrb_raise_type(#{hash}, \"#{label}\");\n"
      out << "#{ind}long #{m_var} = 0;\n#{ind}VALUE #{f_var};\n"
      allowed = []
      fields.each do |f|
        rname = snake(f[:name])
        if f[:function_pointer]
          next
        end

        if f[:anonymous]
          allowed << rname
          out << "#{ind}if ((#{f_var} = rb_hash_lookup2(#{hash}, #{sym(rname)}, Qundef)) != Qundef) {\n"
          out << "#{ind}    #{m_var}++;\n"
          out << "#{ind}    if (!NIL_P(#{f_var})) {\n"
          out << emit_hash_fields(f[:anonymous][:fields], "#{owner}#{f[:name]}.", f_var, depth + 1,
                                  "#{label}.#{f[:name]}", "#{ind}        ")
          out << "#{ind}    }\n#{ind}}\n"
          next
        end

        stmt = f[:array] ? nil : from_ruby_stmt(f[:type], "#{owner}#{f[:name]}", f_var, "#{label}.#{f[:name]}")
        if stmt.nil?
          @report << "from_ruby: skipped #{label}.#{f[:name]} (#{f[:type] ? ctype(f[:type]) : f[:function_pointer]})"
          next
        end
        allowed << rname
        out << "#{ind}if ((#{f_var} = rb_hash_lookup2(#{hash}, #{sym(rname)}, Qundef)) != Qundef) {\n"
        out << "#{ind}    #{m_var}++;\n"
        out << "#{ind}    if (!NIL_P(#{f_var})) { #{stmt} }\n"
        out << "#{ind}}\n"
      end
      out << "#{ind}if (#{m_var} != (long)RHASH_SIZE(#{hash})) clayrb_raise_unknown_keys(#{hash}, \"#{label}\", \"#{allowed.join(',')}\");\n"
      out
    end

    def emit_to_ruby(rec)
      name = rec[:name]
      out = +"VALUE clayrb_to_ruby_#{name}(const #{name} *in) {\n"
      out << "    VALUE h = rb_hash_new_capa(#{rec[:fields].length});\n"
      rec[:fields].each do |f|
        next if f[:function_pointer]

        rname = snake(f[:name])
        union_members =
          if f[:anonymous] then f[:anonymous][:fields]
          elsif f[:type] && kind_of(f[:type]) == :union then @records[f[:type][:base]][:fields]
          end

        if union_members
          out << emit_union_to_ruby(name, f, rname, union_members)
          next
        end

        expr = f[:array] ? nil : to_ruby_expr(f[:type], "in->#{f[:name]}")
        if expr.nil?
          @report << "to_ruby: skipped #{name}.#{f[:name]} (#{ctype(f[:type])})"
          next
        end
        out << "    rb_hash_aset(h, #{sym(rname)}, #{expr});\n"
      end
      out << "    return h;\n}\n\n"
    end

    def emit_union_to_ruby(rec_name, field, rname, members)
      disc = Overrides::DISCRIMINATORS["#{rec_name}.#{field[:name]}"]
      unless disc
        @report << "to_ruby: skipped union #{rec_name}.#{field[:name]} (no discriminator in overrides.rb)"
        return ""
      end
      member_expr = lambda do |mname|
        m = members.find { |x| x[:name] == mname } or raise "unknown union member #{mname} in #{rec_name}.#{field[:name]}"
        "clayrb_union_member(#{sym(snake(mname))}, #{to_ruby_expr(m[:type], "in->#{field[:name]}.#{mname}")})"
      end
      out = +"    {\n        VALUE u;\n        switch (in->#{disc[:by]}) {\n"
      disc[:cases].each { |const, mname| out << "            case #{const}: u = #{member_expr.call(mname)}; break;\n" }
      out << "            default: u = #{disc[:default] ? member_expr.call(disc[:default]) : 'Qnil'}; break;\n"
      out << "        }\n        rb_hash_aset(h, #{sym(rname)}, u);\n    }\n"
    end

    # -------------------------------------------------------------- functions

    def emit_functions
      out = +""
      defs = []
      @ir[:functions].each do |fn|
        cname = fn[:name]
        next if Overrides::MANUAL_FUNCTIONS.include?(cname)

        problem = function_problem(fn)
        if problem
          @report << "function: skipped #{cname} (#{problem}) - bind manually or add to MANUAL_FUNCTIONS"
          next
        end

        rname = Overrides.ruby_function_name(cname)
        cfunc = "clayrb_fn_#{rname}"
        args = fn[:params].each_index.map { |i| "VALUE a#{i}" }
        out << "static VALUE #{cfunc}(#{(['VALUE self'] + args).join(', ')}) {\n"
        out << "    (void)self;\n"
        if Overrides::REQUIRES_LAYOUT.include?(cname)
          out << "    clayrb_require_layout();\n"
        elsif Overrides::OUTSIDE_LAYOUT.include?(cname)
          out << "    clayrb_require_no_layout();\n"
        elsif !Overrides::CONTEXT_FREE.include?(cname)
          out << "    clayrb_require_context();\n"
        end
        fn[:params].each_with_index do |p, i|
          out << "    #{p[:type][:base]} p#{i};\n    memset(&p#{i}, 0, sizeof(p#{i}));\n"
          out << "    #{from_ruby_stmt(p[:type], "p#{i}", "a#{i}", "#{rname}(#{snake(p[:name])})")}\n"
        end
        out << "    #{Overrides::BEFORE[cname]}\n" if Overrides::BEFORE[cname]
        call = "#{cname}(#{fn[:params].each_index.map { |i| "p#{i}" }.join(', ')})"
        if fn[:return][:base] == "void" && fn[:return][:pointer].zero?
          out << "    #{call};\n"
          out << "    #{Overrides::AFTER[cname]}\n" if Overrides::AFTER[cname]
          out << "    clayrb_after_call();\n    return Qnil;\n"
        else
          out << "    #{ctype(fn[:return])} r = #{call};\n"
          out << "    #{Overrides::AFTER[cname]}\n" if Overrides::AFTER[cname]
          out << "    clayrb_after_call();\n"
          out << "    return #{to_ruby_expr(fn[:return], 'r')};\n"
        end
        out << "}\n\n"
        defs << [rname, cfunc, fn[:params].length]
      end
      [out, defs]
    end

    def function_problem(fn)
      fn[:params].each do |p|
        return "function pointer param #{p[:name]}" if p[:function_pointer]
        return "param #{p[:name]}: #{ctype(p[:type])}" if from_ruby_stmt(p[:type], "x", "v", "").nil?
      end
      r = fn[:return]
      return nil if r[:base] == "void" && r[:pointer].zero?
      return "return #{ctype(r)}" if to_ruby_expr(r, "r").nil? || kind_of(r) == :record_ptr

      nil
    end

    # ----------------------------------------------------------------- output

    def emit_header
      out = +banner
      out << "#ifndef CLAYRB_GENERATED_BINDINGS_H\n#define CLAYRB_GENERATED_BINDINGS_H\n\n"
      out << "#include <ruby.h>\n#include \"clay.h\"\n\n"
      out << "#define CLAYRB_CLAY_VERSION \"#{@clay_version}\"\n\n"
      @enums.each_key do |n|
        out << "int clayrb_enum_from_ruby_#{n}(VALUE v);\nVALUE clayrb_enum_to_ruby_#{n}(int v);\n"
      end
      out << "\n"
      @records.each_value do |r|
        next if Overrides::CUSTOM_RECORDS.key?(r[:name])

        out << "void clayrb_from_ruby_#{r[:name]}(VALUE v, #{r[:name]} *out);\n"
        out << "VALUE clayrb_to_ruby_#{r[:name]}(const #{r[:name]} *in);\n" if r[:kind] == "struct"
      end
      out << "\n/* Precompiled structs (Clayrb::Core::Structs::*) */\n"
      precompiled_records.each_with_index { |r, i| out << "#define CLAYRB_REC_#{r[:name]} #{i}\n" }
      out << <<~C

        typedef struct {
            const char *ruby_name;
            size_t size;
            void (*from_ruby)(VALUE v, void *out);
            VALUE (*to_ruby)(const void *in);
            int has_refs;
        } clayrb_record_info;

        extern const clayrb_record_info clayrb_records[];
        extern const int clayrb_record_count;
      C
      out << "\nvoid clayrb_generated_init(VALUE mCore, VALUE mRaw);\n\n#endif\n"
    end

    def emit_source(body, defs)
      out = +banner
      out << <<~C
        #include <limits.h>
        #include <string.h>
        #include "clayrb_core.h"
        #include "generated_bindings.h"

      C
      @symbols.sort.each { |s| out << "static VALUE clayrb_sym_#{s};\n" }
      out << <<~C

        static long long clayrb_num_to_ll(VALUE v, long long lo, long long hi, const char *what) {
            long long n = NUM2LL(v);
            if (n < lo || n > hi) rb_raise(rb_eRangeError, "%s: %lld out of range (%lld..%lld)", what, n, lo, hi);
            return n;
        }

        static unsigned long long clayrb_num_to_ull(VALUE v, unsigned long long hi, const char *what) {
            if (FIXNUM_P(v) ? FIX2LONG(v) < 0 : (RB_TYPE_P(v, T_BIGNUM) && !rb_big_sign(v))) rb_raise(rb_eRangeError, "%s: must not be negative", what);
            if (RB_FLOAT_TYPE_P(v) && RFLOAT_VALUE(v) < 0) rb_raise(rb_eRangeError, "%s: must not be negative", what);
            unsigned long long n = NUM2ULL(v);
            if (n > hi) rb_raise(rb_eRangeError, "%s: %llu out of range (0..%llu)", what, n, hi);
            return n;
        }

        static VALUE clayrb_union_member(VALUE key, VALUE value) {
            VALUE h = rb_hash_new_capa(1);
            rb_hash_aset(h, key, value);
            return h;
        }

      C
      out << body
      precompiled_records.each do |r|
        n = r[:name]
        out << "static void clayrb_from_ruby_any_#{n}(VALUE v, void *out) { clayrb_from_ruby_#{n}(v, (#{n} *)out); }\n"
        out << "static VALUE clayrb_to_ruby_any_#{n}(const void *in) { return clayrb_to_ruby_#{n}((const #{n} *)in); }\n"
      end
      out << "\nconst clayrb_record_info clayrb_records[] = {\n"
      precompiled_records.each do |r|
        n = r[:name]
        out << "    { \"#{Overrides.ruby_enum_module(n)}\", sizeof(#{n}), clayrb_from_ruby_any_#{n}, " \
               "clayrb_to_ruby_any_#{n}, #{has_refs?(r[:fields]) ? 1 : 0} },\n"
      end
      out << "};\nconst int clayrb_record_count = #{precompiled_records.length};\n\n"
      out << "void clayrb_generated_init(VALUE mCore, VALUE mRaw) {\n"
      @symbols.sort.each { |s| out << "    clayrb_sym_#{s} = ID2SYM(rb_intern(\"#{s}\"));\n" }
      out << "\n"
      @enums.each_value do |enum|
        mod = Overrides.ruby_enum_module(enum[:name])
        out << "    {\n        VALUE m = rb_define_module_under(mCore, \"#{mod}\");\n"
        out << "        VALUE values = rb_hash_new();\n"
        enum[:values].zip(enum[:ruby_names]).each do |val, rname|
          out << "        rb_define_const(m, \"#{rname.upcase}\", INT2NUM(#{val[:name]}));\n"
          out << "        rb_hash_aset(values, #{sym(rname)}, INT2NUM(#{val[:name]}));\n"
        end
        out << "        rb_define_const(m, \"VALUES\", rb_obj_freeze(values));\n    }\n"
      end
      out << "\n"
      defs.each do |rname, cfunc, argc|
        out << "    rb_define_module_function(mRaw, \"#{rname}\", #{cfunc}, #{argc});\n"
      end
      out << "}\n"
    end
  end
end
