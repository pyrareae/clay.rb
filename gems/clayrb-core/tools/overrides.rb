# frozen_string_literal: true

module ClayrbGen
  # Everything the generator can't infer from clay.h lives here. When bumping
  # the vendored clay.h, the generator prints a report of anything new it
  # couldn't bind automatically - decide here whether it is skipped, manual,
  # or needs a hint.
  module Overrides
    module_function

    # Records the generator never emits converters for.
    def skip_record?(name)
      name.end_with?("Wrapper") || SKIP_RECORDS.include?(name)
    end

    SKIP_RECORDS = %w[
      Clay_Arena
      Clay_ErrorHandler
      Clay_RenderCommandArray
      Clay_ElementIdArray
    ].freeze

    # Records with hand-written converters in clayrb_core.c.
    CUSTOM_RECORDS = {
      "Clay_String" => { from: "clayrb_string_from_ruby", to: "clayrb_string_to_ruby" },
      "Clay_StringSlice" => { from: nil, to: "clayrb_string_slice_to_ruby" }
    }.freeze

    # Functions bound by hand in clayrb_core.c (they involve callbacks,
    # memory ownership or per-frame bookkeeping).
    MANUAL_FUNCTIONS = %w[
      Clay_CreateArenaWithCapacityAndMemory
      Clay_Initialize
      Clay_GetCurrentContext
      Clay_SetCurrentContext
      Clay_BeginLayout
      Clay_EndLayout
      Clay_OnHover
      Clay_GetPointerOverIds
      Clay_SetMeasureTextFunction
      Clay_SetQueryScrollOffsetFunction
      Clay_RenderCommandArray_Get
      Clay__ConfigureOpenElementPtr
      Clay__OpenTextElement
      Clay__StoreTextElementConfig
      Clay_SetMaxElementCount
      Clay_SetMaxMeasureTextCacheWordCount
    ].freeze
    # ^ The two SetMax* functions mutate capacity without reallocating the
    #   arena, so they are only exposed as Context.new options.

    # Functions safe to call with no clay context initialized.
    CONTEXT_FREE = %w[Clay_MinMemorySize].freeze

    # Functions only valid between begin_layout and end_layout.
    REQUIRES_LAYOUT = %w[
      Clay__OpenElement
      Clay__ConfigureOpenElement
      Clay__CloseElement
      Clay__GetParentElementId
      Clay_Hovered
      Clay_GetScrollOffset
    ].freeze

    # C statements injected around the generated call.
    # BEFORE runs after argument conversion (which may raise) and right
    # before the clay call, so bookkeeping only happens for calls that run.
    BEFORE = {
      "Clay__OpenElement" => "clayrb_ensure_configured();",
      "Clay__ConfigureOpenElement" => "clayrb_before_configure();",
      "Clay__CloseElement" => "clayrb_before_close_element();"
    }.freeze
    AFTER = {
      "Clay__OpenElement" => "clayrb_after_open_element();",
      "Clay__ConfigureOpenElement" => "clayrb_after_configure();",
      "Clay__CloseElement" => "clayrb_after_close_element();"
    }.freeze

    # How to pick the active member of a union when converting C -> Ruby.
    # Key: "Record.field". `by` is a sibling enum field; `cases` maps enum
    # constants to the union member to emit; `default` is used otherwise
    # (nil = emit nothing).
    DISCRIMINATORS = {
      "Clay_RenderCommand.renderData" => {
        by: "commandType",
        cases: {
          "CLAY_RENDER_COMMAND_TYPE_RECTANGLE" => "rectangle",
          "CLAY_RENDER_COMMAND_TYPE_BORDER" => "border",
          "CLAY_RENDER_COMMAND_TYPE_TEXT" => "text",
          "CLAY_RENDER_COMMAND_TYPE_IMAGE" => "image",
          "CLAY_RENDER_COMMAND_TYPE_SCISSOR_START" => "clip",
          "CLAY_RENDER_COMMAND_TYPE_SCISSOR_END" => "clip",
          "CLAY_RENDER_COMMAND_TYPE_CUSTOM" => "custom"
        },
        default: nil
      },
      "Clay_SizingAxis.size" => {
        by: "type",
        cases: { "CLAY__SIZING_TYPE_PERCENT" => "percent" },
        default: "minMax"
      }
    }.freeze

    # Ruby-facing name for a C function.
    def ruby_function_name(c_name)
      snake(c_name.sub(/\AClay_+/, ""))
    end

    # Ruby-facing module name for an enum type: Clay__SizingType -> SizingType
    def ruby_enum_module(c_name)
      c_name.sub(/\AClay_+/, "")
    end

    def snake(name)
      name.gsub(/([A-Z]+)([A-Z][a-z])/, '\1_\2')
          .gsub(/([a-z\d])([A-Z])/, '\1_\2')
          .downcase
    end
  end
end
