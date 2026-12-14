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

    # Note: Clay_UpdateScrollContainers is bound generically; its AFTER hook
    # records that the app fed scroll input this frame (see begin_layout).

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

    # Functions only valid outside a layout (before begin_layout or after
    # end_layout); each is unsafe or wrong mid-layout in clay:
    # - SetPointerState uses layoutElementChildrenBuffer as its DFS stack,
    #   clobbering the pending children of open elements (crashes end_layout),
    #   and fires on_hover callbacks whose user_data indexes the previous
    #   frame's frame_objects, which begin_layout cleared.
    # - UpdateScrollContainers drops scroll entries not yet re-declared this
    #   frame (losing their positions) and clamps against half-built elements.
    # - ResetMeasureTextCache from inside the measure_text callback (which only
    #   runs mid-layout) corrupts the cache entry being built.
    # - SetLayoutDimensions: the root was already sized at begin_layout, but
    #   culling and the debug view would use the new size (inconsistent frame).
    # - GetScrollContainerData: scroll entries for containers not yet
    #   re-declared this frame point at slots of the half-built layoutElements
    #   array, so it can say found: false for an existing container or return
    #   another element's clip config. (GetElementData and PointerOver only read
    #   the persistent hash map / pointer state, so they stay usable mid-layout
    #   and report the previous frame.)
    OUTSIDE_LAYOUT = %w[
      Clay_SetPointerState
      Clay_UpdateScrollContainers
      Clay_ResetMeasureTextCache
      Clay_SetLayoutDimensions
      Clay_GetScrollContainerData
    ].freeze
    # (set_scroll_position, hand-written, is restricted the same way.)
    OUTSIDE_LAYOUT_NOTE = "Only valid outside a layout (before {begin_layout} or after {end_layout})."

    # C statements injected around the generated call.
    # BEFORE runs after argument conversion (which may raise) and right
    # before the clay call, so bookkeeping only happens for calls that run.
    BEFORE = {
      "Clay__OpenElement" => "clayrb_ensure_configured();",
      "Clay__ConfigureOpenElement" => "clayrb_before_configure(&p0);",
      "Clay__CloseElement" => "clayrb_before_close_element();"
    }.freeze
    AFTER = {
      "Clay__OpenElement" => "clayrb_after_open_element();",
      "Clay__ConfigureOpenElement" => "clayrb_after_configure();",
      "Clay__CloseElement" => "clayrb_after_close_element();",
      "Clay_UpdateScrollContainers" => "clayrb_after_scroll_update();"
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

    # ---------------------------------------------------------- docs
    # clay.h documents almost everything; these fill the gaps (clay's internal
    # macro-support functions, and the functions bound by hand in
    # clayrb_core.c). Used by tools/yard_emitter.rb.

    TYPE_DOCS = {
      "Clay_ElementDeclaration" => "Everything about one element: id, layout, colors, and the optional " \
                                   "image/floating/clip/border/custom behaviours. This is what " \
                                   "{Raw.configure_open_element} takes (the C `CLAY({...})` macro's argument)."
    }.freeze

    # Extra docs for generated functions (appended to clay's, if any).
    FUNCTION_DOCS = {
      "Clay__OpenElement" => "Opens a new element as a child of the currently open one. Must be followed by " \
                             "exactly one {configure_open_element} (or {configure_open_element_with}), then its " \
                             "children, then {close_element}. The C `CLAY()` macro does this sequence.",
      "Clay__ConfigureOpenElement" => "Configures the element just opened with {open_element}. Call exactly once " \
                                      "per element. If you skip it, clayrb configures the element with an empty " \
                                      "declaration before anything else happens to it.",
      "Clay__CloseElement" => "Closes the most recently opened element. Raises {LayoutStateError} without a " \
                              "matching {open_element}.",
      "Clay__HashString" => "Hashes a string into an element id, like the C `CLAY_ID`/`CLAY_IDI` macros: " \
                            "`hash_string(\"row\", i, 0)` == `CLAY_IDI(\"row\", i)`. Pass the returned Hash " \
                            "(or a {Structs::ElementId} built from it) as `id:` in a declaration. Use " \
                            "{get_parent_element_id} as `seed` for `CLAY_ID_LOCAL`-style ids.",
      "Clay__GetParentElementId" => "The id (Integer) of the element currently open; use as the `seed` of " \
                                    "{hash_string} for ids local to the parent."
    }.freeze

    # Docs for the hand-bound Raw functions (clayrb_core.c), keyed by Ruby name.
    # params: { name:, types:, desc:, signature: (as shown in the method header) }
    MANUAL_FUNCTION_DOCS = {
      "begin_layout" => {
        c: "Clay_BeginLayout", params: [], returns: ["void", nil],
        doc: "Starts a frame on the current {Context}. Resets the per-frame string arena and object " \
             "registry, so {RenderCommands} from the previous frame become stale.",
        raises: ["LayoutStateError if a layout is already in progress"]
      },
      "end_layout" => {
        c: "Clay_EndLayout", params: [], returns: ["RenderCommands", "valid until the next begin_layout on this context"],
        doc: "Finishes the frame, computes the layout and returns its render commands. Elements still " \
             "open are closed first (and reported). Exceptions raised by callbacks during the frame " \
             "(text measurement, hover) are re-raised here.",
        raises: ["LayoutStateError if elements were left open (they are closed automatically first)",
                 "LayoutError if clay reported errors and `context.raise_errors?` (the default); " \
                 "the exception carries `errors` and the frame's `render_commands`"]
      },
      "open_text_element" => {
        c: "Clay__OpenTextElement",
        params: [
          { name: "text", types: "String, Symbol", desc: "copied; clay may wrap it over several lines" },
          { name: "config", signature: "config = nil", types: "Hash, Structs::TextElementConfig, nil",
            desc: "see {Structs::TextElementConfig}" },
          { name: "overrides", signature: "overrides = nil", types: "Hash, nil",
            desc: "applied on top of `config`, field by field" }
        ],
        returns: ["void", nil],
        doc: "Adds a text element as a child of the open element (the C `CLAY_TEXT` macro). Text is " \
             "measured with the context's `measure_text` callable.\n\nOnly valid between {begin_layout} " \
             "and {end_layout}."
      },
      "configure_open_element_with" => {
        params: [
          { name: "base", types: "Hash, Structs::ElementDeclaration, nil", desc: "usually a precompiled declaration" },
          { name: "overrides", types: "Hash, nil", desc: "fields to change; nested structs are merged field by field" }
        ],
        returns: ["void", nil],
        doc: "Like {configure_open_element}, but applies `overrides` on top of `base` in C, without " \
             "merging Ruby Hashes. This is how `Clayrb::Style`s take per-use overrides.\n\nOnly valid " \
             "between {begin_layout} and {end_layout}.",
        raises: ["LayoutStateError unless called once, right after open_element"]
      },
      "on_hover" => {
        c: "Clay_OnHover",
        params: [
          { name: "callable", signature: "callable = nil, &block", types: "#call, nil",
            desc: "called as `callable.call(element_id_hash, pointer_data_hash)`; or pass a block" }
        ],
        returns: ["void", nil],
        doc: "Registers a hover callback for the element currently being declared (call it after " \
             "configuring the element). clay invokes it during the next {set_pointer_state} while the " \
             "pointer is over the element; an exception it raises is re-raised from that call."
      },
      "set_scroll_position" => {
        params: [
          { name: "element_id", types: "Hash, Structs::ElementId", desc: "id of a clip/scroll element from the last layout" },
          { name: "position", types: "Hash, Structs::Vector2, Array", desc: "new scroll position; content offsets are negative (`[0, -40]` = scrolled 40 down)" }
        ],
        returns: ["Boolean", "false if no scroll container with that id exists"],
        doc: "Sets a scroll container's scroll position, e.g. to keep a selection in view or reset scrolling. " \
             "Takes effect from the next layout (read it back with {get_scroll_offset} inside the element, " \
             "or {get_scroll_container_data}). clay clamps it to the content on the next scroll update.",
        raises: ["LayoutStateError if called between begin_layout and end_layout"],
        state: OUTSIDE_LAYOUT_NOTE
      },
      "get_pointer_over_ids" => {
        c: "Clay_GetPointerOverIds", params: [],
        returns: ["Array<Hash>", "element ids shaped like {Structs::ElementId}, innermost last"],
        doc: "Every element under the pointer, as of the last {set_pointer_state}."
      }
    }.freeze

    # clay functions that have no Raw binding, and what to point readers at.
    FUNCTION_EQUIVALENTS = {
      "Clay_Initialize" => "{Context#initialize Context.new}",
      "Clay_SetMeasureTextFunction" => "{Context#measure_text}",
      "Clay_SetMaxElementCount" => "`Context.new(max_element_count:)`",
      "Clay_SetMaxMeasureTextCacheWordCount" => "`Context.new(max_measure_text_cache_word_count:)`",
      "Clay_CreateArenaWithCapacityAndMemory" => "{Context#initialize Context.new}",
      "Clay_SetCurrentContext" => "{Context#make_current}",
      "Clay_GetCurrentContext" => "{Context.current}"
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
