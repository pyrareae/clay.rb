# frozen_string_literal: true

# GENERATED FILE - DO NOT EDIT.
# Produced by gems/clayrb-core/tools/generate.rb from vendor/clay.h (0.14).
# Descriptions are clay's own documentation, with C names translated to
# their Ruby equivalents.
#
# This file only carries YARD documentation for the C extension. It is
# never loaded: the real implementations live in ext/clayrb_core.
# (YARD reads it statically; the guard stops it running if required.)
return unless Object.const_defined?(:YARD)

module Clayrb
  module Core
    # One module function per clay function, named in snake_case
    # (`Clay_SetPointerState` -> `set_pointer_state`, `Clay__OpenElement` ->
    # `open_element`). Most are generated from clay.h.
    #
    # Arguments convert from Ruby automatically: structs are Hashes with
    # snake_case keys (or precompiled {Structs} objects; all-number structs
    # also take an Array or a single Numeric), enums are Symbols, strings are
    # Strings. Unknown keys, bad enum values and out-of-range integers raise
    # `ArgumentError`/`RangeError`.
    #
    # Every function needs a current {Context}; element functions also need
    # to run between {begin_layout} and {end_layout}, while input and
    # frame-setup functions ({set_pointer_state}, {update_scroll_containers},
    # {set_layout_dimensions}, {reset_measure_text_cache},
    # {set_scroll_position}, {get_scroll_container_data}) must run outside
    # one. Calls in the wrong state raise {LayoutStateError} instead of
    # crashing clay or returning half-built data.
    #
    # @example One frame with the raw API
    #   ctx = Clayrb::Core::Context.new(width: 80, height: 24, measure_text: ->(t, _) { [t.size, 1] })
    #   Raw = Clayrb::Core::Raw
    #   Raw.begin_layout
    #   Raw.open_element
    #   Raw.configure_open_element(layout: { padding: 1 }, background_color: [30, 30, 46, 255])
    #   Raw.open_text_element("hello", text_color: [255, 255, 255, 255])
    #   Raw.close_element
    #   commands = Raw.end_layout
    # @see Context#layout
    module Raw
      # Starts a frame on the current {Context}. Resets the per-frame string arena and object registry, so {RenderCommands} from the previous frame become stale.
      #
      # From clay: Called before starting any layout declarations.
      # @return [void]
      # @raise LayoutStateError if a layout is already in progress
      # @note C: `Clay_BeginLayout`
      def self.begin_layout(); end

      # Closes the most recently opened element. Raises {LayoutStateError} without a matching {open_element}.
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @return [void]
      # @note C: `void Clay__CloseElement(void)`
      def self.close_element(); end

      # Configures the element just opened with {open_element}. Call exactly once per element. If you skip it, clayrb configures the element with an empty declaration before anything else happens to it.
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @param config [Hash, Structs::ElementDeclaration] see {Structs::ElementDeclaration}
      # @return [void]
      # @note C: `void Clay__ConfigureOpenElement(const Clay_ElementDeclaration config)`
      def self.configure_open_element(config); end

      # Like {configure_open_element}, but applies `overrides` on top of `base` in C, without merging Ruby Hashes. This is how `Clayrb::Style`s take per-use overrides.
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @param base [Hash, Structs::ElementDeclaration, nil] usually a precompiled declaration
      # @param overrides [Hash, nil] fields to change; nested structs are merged field by field
      # @return [void]
      # @raise LayoutStateError unless called once, right after open_element
      def self.configure_open_element_with(base, overrides); end

      # Finishes the frame, computes the layout and returns its render commands. Elements still open are closed first (and reported). Exceptions raised by callbacks during the frame (text measurement, hover) are re-raised here.
      #
      # From clay: Called when all layout declarations are finished.
      # Computes the layout and generates and returns the array of render commands to draw.
      # @return [RenderCommands] valid until the next begin_layout on this context
      # @raise LayoutStateError if elements were left open (they are closed automatically first)
      # @raise LayoutError if clay reported errors and `context.raise_errors?` (the default); the exception carries `errors` and the frame's `render_commands`
      # @note C: `Clay_EndLayout`
      def self.end_layout(); end

      # Returns layout data such as the final calculated bounding box for an element with a given ID.
      # The returned {Structs::ElementData} contains a `found` bool that will be true if an element with the provided ID was found.
      # This ID can be calculated either with `CLAY_ID`() for string literal IDs, or {Raw.get_element_id} for dynamic strings.
      # @param id [Hash, Structs::ElementId] see {Structs::ElementId}
      # @return [Hash] shaped like {Structs::ElementData}
      # @note C: `Clay_ElementData Clay_GetElementData(Clay_ElementId id)`
      def self.get_element_data(id); end

      # Calculates a hash ID from the given idString.
      # Generally only used for dynamic strings when `Raw.hash_string("stringLiteral", 0, 0)` can't be used.
      # @param id_string [String, Symbol]
      # @return [Hash] shaped like {Structs::ElementId}
      # @note C: `Clay_ElementId Clay_GetElementId(Clay_String idString)`
      def self.get_element_id(id_string); end

      # Calculates a hash ID from the given idString and index.
      # - index is used to avoid constructing dynamic ID strings in loops.
      # Generally only used for dynamic strings when `Raw.hash_string("stringLiteral", index, 0)` can't be used.
      # @param id_string [String, Symbol]
      # @param index [Integer] 0..4294967295
      # @return [Hash] shaped like {Structs::ElementId}
      # @note C: `Clay_ElementId Clay_GetElementIdWithIndex(Clay_String idString, uint32_t index)`
      def self.get_element_id_with_index(id_string, index); end

      # Returns the maximum number of UI elements supported by Clay's current configuration.
      # @return [Integer]
      # @note C: `int32_t Clay_GetMaxElementCount(void)`
      def self.get_max_element_count(); end

      # Returns the maximum number of measured "words" (whitespace seperated runs of characters) that Clay can store in its internal text measurement cache.
      # @return [Integer]
      # @note C: `int32_t Clay_GetMaxMeasureTextCacheWordCount(void)`
      def self.get_max_measure_text_cache_word_count(); end

      # The id (Integer) of the element currently open; use as the `seed` of {hash_string} for ids local to the parent.
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @return [Integer]
      # @note C: `uint32_t Clay__GetParentElementId(void)`
      def self.get_parent_element_id(); end

      # Every element under the pointer, as of the last {set_pointer_state}.
      #
      # From clay: Returns the array of element IDs that the pointer is currently over.
      # @return [Array<Hash>] element ids shaped like {Structs::ElementId}, innermost last
      # @note C: `Clay_GetPointerOverIds`
      def self.get_pointer_over_ids(); end

      # Returns data representing the state of the scrolling element with the provided ID.
      # The returned {Structs::ScrollContainerData} contains a `found` bool that will be true if a scroll element was found with the provided ID.
      # An imperative function that returns true if the pointer position provided by {Raw.set_pointer_state} is within the element with the provided ID's bounding box.
      # This ID can be calculated either with `CLAY_ID`() for string literal IDs, or {Raw.get_element_id} for dynamic strings.
      #
      # Only valid outside a layout (before {begin_layout} or after {end_layout}).
      # @param id [Hash, Structs::ElementId] see {Structs::ElementId}
      # @return [Hash] shaped like {Structs::ScrollContainerData}
      # @note C: `Clay_ScrollContainerData Clay_GetScrollContainerData(Clay_ElementId id)`
      def self.get_scroll_container_data(id); end

      # Returns the internally stored scroll offset for the currently open element.
      # Generally intended for use with clip elements to create scrolling containers.
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @return [Hash] shaped like {Structs::Vector2}
      # @note C: `Clay_Vector2 Clay_GetScrollOffset(void)`
      def self.get_scroll_offset(); end

      # Hashes a string into an element id, like the C `CLAY_ID`/`CLAY_IDI` macros: `hash_string("row", i, 0)` == `CLAY_IDI("row", i)`. Pass the returned Hash (or a {Structs::ElementId} built from it) as `id:` in a declaration. Use {get_parent_element_id} as `seed` for `CLAY_ID_LOCAL`-style ids.
      # @param key [String, Symbol]
      # @param offset [Integer] 0..4294967295
      # @param seed [Integer] 0..4294967295
      # @return [Hash] shaped like {Structs::ElementId}
      # @note C: `Clay_ElementId Clay__HashString(Clay_String key, uint32_t offset, uint32_t seed)`
      def self.hash_string(key, offset, seed); end

      # Returns true if the pointer position provided by {Raw.set_pointer_state} is within the current element's bounding box.
      # Works during element declaration, e.g. CLAY({ `background_color` = {Raw.hovered} ? BLUE : RED });
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @return [Boolean]
      # @note C: `bool Clay_Hovered(void)`
      def self.hovered(); end

      # Returns true if Clay's internal debug tools are currently enabled.
      # @return [Boolean]
      # @note C: `bool Clay_IsDebugModeEnabled(void)`
      def self.is_debug_mode_enabled(); end

      # Returns the size, in bytes, of the minimum amount of memory Clay requires to operate at its current settings.
      #
      # Works without a current {Context}.
      # @return [Integer]
      # @note C: `uint32_t Clay_MinMemorySize(void)`
      def self.min_memory_size(); end

      # Registers a hover callback for the element currently being declared (call it after configuring the element). clay invokes it during the next {set_pointer_state} while the pointer is over the element; an exception it raises is re-raised from that call.
      #
      # From clay: Bind a callback that will be called when the pointer position provided by {Raw.set_pointer_state} is within the current element's bounding box.
      # - onHoverFunction is a function pointer to a user defined function.
      # - userData is a pointer that will be transparently passed through when the onHoverFunction is called.
      # @param callable [#call, nil] called as `callable.call(element_id_hash, pointer_data_hash)`; or pass a block
      # @return [void]
      # @note C: `Clay_OnHover`
      def self.on_hover(callable = nil, &block); end

      # Opens a new element as a child of the currently open one. Must be followed by exactly one {configure_open_element} (or {configure_open_element_with}), then its children, then {close_element}. The C `CLAY()` macro does this sequence.
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @return [void]
      # @note C: `void Clay__OpenElement(void)`
      def self.open_element(); end

      # Adds a text element as a child of the open element (the C `CLAY_TEXT` macro). Text is measured with the context's `measure_text` callable.
      #
      # Only valid between {begin_layout} and {end_layout}.
      # @param text [String, Symbol] copied; clay may wrap it over several lines
      # @param config [Hash, Structs::TextElementConfig, nil] see {Structs::TextElementConfig}
      # @param overrides [Hash, nil] applied on top of `config`, field by field
      # @return [void]
      # @note C: `Clay__OpenTextElement`
      def self.open_text_element(text, config = nil, overrides = nil); end

      # An imperative function that returns true if the pointer position provided by {Raw.set_pointer_state} is within the element with the provided ID's bounding box.
      # This ID can be calculated either with `CLAY_ID`() for string literal IDs, or {Raw.get_element_id} for dynamic strings.
      # @param element_id [Hash, Structs::ElementId] see {Structs::ElementId}
      # @return [Boolean]
      # @note C: `bool Clay_PointerOver(Clay_ElementId elementId)`
      def self.pointer_over(element_id); end

      # Resets Clay's internal text measurement cache. Useful if font mappings have changed or fonts have been reloaded.
      #
      # Only valid outside a layout (before {begin_layout} or after {end_layout}).
      # @return [void]
      # @note C: `void Clay_ResetMeasureTextCache(void)`
      def self.reset_measure_text_cache(); end

      # Enables and disables visibility culling. By default, Clay will not generate render commands for elements whose bounding box is entirely outside the screen.
      # @param enabled [Boolean]
      # @return [void]
      # @note C: `void Clay_SetCullingEnabled(bool enabled)`
      def self.set_culling_enabled(enabled); end

      # Enables and disables Clay's internal debug tools.
      # This state is retained and does not need to be set each frame.
      # @param enabled [Boolean]
      # @return [void]
      # @note C: `void Clay_SetDebugModeEnabled(bool enabled)`
      def self.set_debug_mode_enabled(enabled); end

      # Updates the layout dimensions in response to the window or outer container being resized.
      #
      # Only valid outside a layout (before {begin_layout} or after {end_layout}).
      # @param dimensions [Hash, Structs::Dimensions, Array, Numeric] see {Structs::Dimensions}
      # @return [void]
      # @note C: `void Clay_SetLayoutDimensions(Clay_Dimensions dimensions)`
      def self.set_layout_dimensions(dimensions); end

      # Sets the state of the "pointer" (i.e. the mouse or touch) in Clay's internal data. Used for detecting and responding to mouse events in the debug view,
      # as well as for {Raw.hovered} and scroll element handling.
      #
      # Only valid outside a layout (before {begin_layout} or after {end_layout}).
      # @param position [Hash, Structs::Vector2, Array, Numeric] see {Structs::Vector2}
      # @param pointer_down [Boolean]
      # @return [void]
      # @note C: `void Clay_SetPointerState(Clay_Vector2 position, bool pointerDown)`
      def self.set_pointer_state(position, pointer_down); end

      # Sets a scroll container's scroll position, e.g. to keep a selection in view or reset scrolling. Takes effect from the next layout (read it back with {get_scroll_offset} inside the element, or {get_scroll_container_data}). clay clamps it to the content on the next scroll update.
      #
      # Only valid outside a layout (before {begin_layout} or after {end_layout}).
      # @param element_id [Hash, Structs::ElementId] id of a clip/scroll element from the last layout
      # @param position [Hash, Structs::Vector2, Array] new scroll position; content offsets are negative (`[0, -40]` = scrolled 40 down)
      # @return [Boolean] false if no scroll container with that id exists
      # @raise LayoutStateError if called between begin_layout and end_layout
      def self.set_scroll_position(element_id, position); end

      # Updates the state of Clay's internal scroll data, updating scroll content positions if scrollDelta is non zero, and progressing momentum scrolling.
      # - enableDragScrolling when set to true will enable mobile device like "touch drag" scroll of scroll containers, including momentum scrolling after the touch has ended.
      # - scrollDelta is the amount to scroll this frame on each axis in pixels.
      # - deltaTime is the time in seconds since the last "frame" (scroll update)
      #
      # Only valid outside a layout (before {begin_layout} or after {end_layout}).
      # @param enable_drag_scrolling [Boolean]
      # @param scroll_delta [Hash, Structs::Vector2, Array, Numeric] see {Structs::Vector2}
      # @param delta_time [Numeric]
      # @return [void]
      # @note C: `void Clay_UpdateScrollContainers(bool enableDragScrolling, Clay_Vector2 scrollDelta, float deltaTime)`
      def self.update_scroll_containers(enable_drag_scrolling, scroll_delta, delta_time); end

    end

    # Precompiled clay structs: one class per clay struct type.
    #
    # Every place clayrb takes a struct as a Hash also accepts the matching
    # `Structs` object. `Structs::Foo.new(hash)` validates and converts the Hash
    # to the C struct once; passing it to clay afterwards is a memcpy. The
    # object owns copies of its strings and keeps referenced Ruby objects
    # alive, so it can be reused every frame. Instances are frozen.
    #
    # Each class documents the Hash keys it accepts. Keys are optional:
    # omitted keys (and `nil` values) leave the field zeroed, which for enums
    # means their first value - usually clay's default.
    #
    # @example
    #   CARD = Clayrb::Core::Structs::ElementDeclaration.new(layout: { padding: 8 }, corner_radius: 4)
    #   Raw.configure_open_element(CARD)
    #   Raw.configure_open_element_with(CARD, background_color: [255, 0, 0, 255])
    # @see Clayrb::Core::Struct
    module Structs
      # C type: `Clay_Dimensions`. Also accepts an Array of up to 2 values in field order (`[width, height]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`width`** (Numeric)
      # - **`height`** (Numeric)
      class Dimensions < Clayrb::Core::Struct; end

      # C type: `Clay_Vector2`. Also accepts an Array of up to 2 values in field order (`[x, y]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`x`** (Numeric)
      # - **`y`** (Numeric)
      class Vector2 < Clayrb::Core::Struct; end

      # Internally clay conventionally represents colors as 0-255, but interpretation is up to the renderer.
      #
      # C type: `Clay_Color`. Also accepts an Array of up to 4 values in field order (`[r, g, b, a]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`r`** (Numeric)
      # - **`g`** (Numeric)
      # - **`b`** (Numeric)
      # - **`a`** (Numeric)
      class Color < Clayrb::Core::Struct; end

      # C type: `Clay_BoundingBox`. Also accepts an Array of up to 4 values in field order (`[x, y, width, height]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`x`** (Numeric)
      # - **`y`** (Numeric)
      # - **`width`** (Numeric)
      # - **`height`** (Numeric)
      class BoundingBox < Clayrb::Core::Struct; end

      # Primarily created via the `CLAY_ID`(), `CLAY_IDI`(), `CLAY_ID_LOCAL`() and `CLAY_IDI_LOCAL`() macros.
      # Represents a hashed string ID used for identifying and finding specific clay UI elements, required
      # by functions such as {Raw.pointer_over} and {Raw.get_element_data}.
      #
      # C type: `Clay_ElementId`.
      #
      # ## Keys
      #
      # - **`id`** (Integer) - 0..4294967295. The resulting hash generated from the other fields.
      # - **`offset`** (Integer) - 0..4294967295. A numerical offset applied after computing the hash from stringId.
      # - **`base_id`** (Integer) - 0..4294967295. A base hash value to start from, for example the parent element ID is used when calculating `CLAY_ID_LOCAL`().
      # - **`string_id`** (String, Symbol) - The string id to hash.
      class ElementId < Clayrb::Core::Struct; end

      # Controls the "radius", or corner rounding of elements, including rectangles, borders and images.
      # The rounding is determined by drawing a circle inset into the element corner by (radius, radius) pixels.
      #
      # C type: `Clay_CornerRadius`. Also accepts an Array of up to 4 values in field order (`[top_left, top_right, bottom_left, bottom_right]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`top_left`** (Numeric)
      # - **`top_right`** (Numeric)
      # - **`bottom_left`** (Numeric)
      # - **`bottom_right`** (Numeric)
      class CornerRadius < Clayrb::Core::Struct; end

      # Controls how child elements are aligned on each axis.
      #
      # C type: `Clay_ChildAlignment`.
      #
      # ## Keys
      #
      # - **`x`** (Symbol, Integer) - one of `:left`, `:right`, `:center` (see {LayoutAlignmentX}). Controls alignment of children along the x axis.
      # - **`y`** (Symbol, Integer) - one of `:top`, `:bottom`, `:center` (see {LayoutAlignmentY}). Controls alignment of children along the y axis.
      class ChildAlignment < Clayrb::Core::Struct; end

      # Controls the minimum and maximum size in pixels that this element is allowed to grow or shrink to,
      # overriding sizing types such as FIT or GROW.
      #
      # C type: `Clay_SizingMinMax`. Also accepts an Array of up to 2 values in field order (`[min, max]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`min`** (Numeric) - The smallest final size of the element on this axis will be this value in pixels.
      # - **`max`** (Numeric) - The largest final size of the element on this axis will be this value in pixels.
      class SizingMinMax < Clayrb::Core::Struct; end

      # Controls the sizing of this element along one axis inside its parent container.
      #
      # C type: `Clay_SizingAxis`.
      #
      # ## Keys
      #
      # - **`size`** (Hash) - set exactly one of:
      #   - **`min_max`** (Hash, Structs::SizingMinMax, Array, Numeric) - see {Structs::SizingMinMax}. Controls the minimum and maximum size in pixels that this element is allowed to grow or shrink to, overriding sizing types such as FIT or GROW.
      #   - **`percent`** (Numeric) - Expects 0-1 range. Clamps the axis size to a percent of the parent container's axis size minus padding and child gaps.
      # - **`type`** (Symbol, Integer) - one of `:fit`, `:grow`, `:percent`, `:fixed` (see {SizingType}). Controls how the element takes up space inside its parent container.
      class SizingAxis < Clayrb::Core::Struct; end

      # Controls the sizing of this element along one axis inside its parent container.
      #
      # C type: `Clay_Sizing`.
      #
      # ## Keys
      #
      # - **`width`** (Hash, Structs::SizingAxis) - see {Structs::SizingAxis}. Controls the width sizing of the element, along the x axis.
      # - **`height`** (Hash, Structs::SizingAxis) - see {Structs::SizingAxis}. Controls the height sizing of the element, along the y axis.
      class Sizing < Clayrb::Core::Struct; end

      # Controls "padding" in pixels, which is a gap between the bounding box of this element and where its children
      # will be placed.
      #
      # C type: `Clay_Padding`. Also accepts an Array of up to 4 values in field order (`[left, right, top, bottom]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`left`** (Integer) - 0..65535
      # - **`right`** (Integer) - 0..65535
      # - **`top`** (Integer) - 0..65535
      # - **`bottom`** (Integer) - 0..65535
      class Padding < Clayrb::Core::Struct; end

      # Controls various settings that affect the size and position of an element, as well as the sizes and positions
      # of any child elements.
      #
      # C type: `Clay_LayoutConfig`.
      #
      # ## Keys
      #
      # - **`sizing`** (Hash, Structs::Sizing) - see {Structs::Sizing}. Controls the sizing of this element inside it's parent container, including FIT, GROW, PERCENT and FIXED sizing.
      # - **`padding`** (Hash, Structs::Padding, Array, Numeric) - see {Structs::Padding}. Controls "padding" in pixels, which is a gap between the bounding box of this element and where its children will be placed.
      # - **`child_gap`** (Integer) - 0..65535. Controls the gap in pixels between child elements along the layout axis (horizontal gap for LEFT_TO_RIGHT, vertical gap for TOP_TO_BOTTOM).
      # - **`child_alignment`** (Hash, Structs::ChildAlignment) - see {Structs::ChildAlignment}. Controls how child elements are aligned on each axis.
      # - **`layout_direction`** (Symbol, Integer) - one of `:left_to_right`, `:top_to_bottom` (see {LayoutDirection}). Controls the direction in which child elements will be automatically laid out.
      class LayoutConfig < Clayrb::Core::Struct; end

      # Controls various functionality related to text elements.
      #
      # C type: `Clay_TextElementConfig`.
      #
      # ## Keys
      #
      # - **`user_data`** (Object) - any Ruby object; passed through clay unchanged. A pointer that will be transparently passed through to the resulting render command.
      # - **`text_color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. The RGBA color of the font to render, conventionally specified as 0-255.
      # - **`font_id`** (Integer) - 0..65535. An integer transparently passed to `Clay_MeasureText` to identify the font to use.
      #   The debug view will pass fontId = 0 for its internal text.
      # - **`font_size`** (Integer) - 0..65535. Controls the size of the font. Handled by the function provided to `Clay_MeasureText`.
      # - **`letter_spacing`** (Integer) - 0..65535. Controls extra horizontal spacing between characters. Handled by the function provided to `Clay_MeasureText`.
      # - **`line_height`** (Integer) - 0..65535. Controls additional vertical space between wrapped lines of text.
      # - **`wrap_mode`** (Symbol, Integer) - one of `:words`, `:newlines`, `:none` (see {TextElementConfigWrapMode}). Controls how text "wraps", that is how it is broken into multiple lines when there is insufficient horizontal space.
      #   - `:words` (default) breaks on whitespace characters.
      #   - `:newlines` doesn't break on space characters, only on newlines.
      #   - `:none` disables wrapping entirely.
      # - **`text_alignment`** (Symbol, Integer) - one of `:left`, `:center`, `:right` (see {TextAlignment}). Controls how wrapped lines of text are horizontally aligned within the outer text bounding box.
      #   - `:left` (default) - Horizontally aligns wrapped lines of text to the left hand side of their bounding box.
      #   - `:center` - Horizontally aligns wrapped lines of text to the center of their bounding box.
      #   - `:right` - Horizontally aligns wrapped lines of text to the right hand side of their bounding box.
      class TextElementConfig < Clayrb::Core::Struct; end

      # Controls various settings related to aspect ratio scaling element.
      #
      # C type: `Clay_AspectRatioElementConfig`. Also accepts an Array of up to 1 values in field order (`[aspect_ratio]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`aspect_ratio`** (Numeric) - A float representing the target "Aspect ratio" for an element, which is its final width divided by its final height.
      class AspectRatioElementConfig < Clayrb::Core::Struct; end

      # Controls various settings related to image elements.
      #
      # C type: `Clay_ImageElementConfig`.
      #
      # ## Keys
      #
      # - **`image_data`** (Object) - any Ruby object; passed through clay unchanged. A transparent pointer used to pass image data through to the renderer.
      class ImageElementConfig < Clayrb::Core::Struct; end

      # Controls where a floating element is offset relative to its parent element.
      #
      # C type: `Clay_FloatingAttachPoints`.
      #
      # ## Keys
      #
      # - **`element`** (Symbol, Integer) - one of `:left_top`, `:left_center`, `:left_bottom`, `:center_top`, `:center_center`, `:center_bottom`, `:right_top`, `:right_center`, `:right_bottom` (see {FloatingAttachPointType}). Controls the origin point on a floating element that attaches to its parent.
      # - **`parent`** (Symbol, Integer) - one of `:left_top`, `:left_center`, `:left_bottom`, `:center_top`, `:center_center`, `:center_bottom`, `:right_top`, `:right_center`, `:right_bottom` (see {FloatingAttachPointType}). Controls the origin point on the parent element that the floating element attaches to.
      class FloatingAttachPoints < Clayrb::Core::Struct; end

      # Controls various settings related to "floating" elements, which are elements that "float" above other elements, potentially overlapping their boundaries,
      # and not affecting the layout of sibling or parent elements.
      #
      # C type: `Clay_FloatingElementConfig`.
      #
      # ## Keys
      #
      # - **`offset`** (Hash, Structs::Vector2, Array, Numeric) - see {Structs::Vector2}. Offsets this floating element by the provided x,y coordinates from its attachPoints.
      # - **`expand`** (Hash, Structs::Dimensions, Array, Numeric) - see {Structs::Dimensions}. Expands the boundaries of the outer floating element without affecting its children.
      # - **`parent_id`** (Integer) - 0..4294967295. When used in conjunction with `attach_to` = `:element_with_id`, attaches this floating element to the element in the hierarchy with the provided ID.
      #   Hint: attach the ID to the other element with `id` = `Raw.hash_string("yourId", 0, 0)`, and specify the id the same way, with `parent_id` = `Raw.hash_string("yourId", 0, 0)`.id
      # - **`z_index`** (Integer) - -32768..32767. Controls the z index of this floating element and all its children. Floating elements are sorted in ascending z order before output.
      #   zIndex is also passed to the renderer for all elements contained within this floating element.
      # - **`attach_points`** (Hash, Structs::FloatingAttachPoints) - see {Structs::FloatingAttachPoints}. Controls how mouse pointer events like hover and click are captured or passed through to elements underneath / behind a floating element.
      #   Enum is of the form CLAY_ATTACH_POINT_foo_bar. See {Structs::FloatingAttachPoints} for more details.
      #   Note: see [diagram](https://github.com/user-attachments/assets/b8c6dfaa-c1b1-41a4-be55-013473e4a6ce)
      #   and [diagram](https://github.com/user-attachments/assets/ebe75e0d-1904-46b0-982d-418f929d1516) for a visual explanation.
      # - **`pointer_capture_mode`** (Symbol, Integer) - one of `:capture`, `:passthrough` (see {PointerCaptureMode}). Controls how mouse pointer events like hover and click are captured or passed through to elements underneath a floating element.
      #   - `:capture` (default) - "Capture" the pointer event and don't allow events like hover and click to pass through to elements underneath.
      #   - `:passthrough` - Transparently pass through pointer events like hover and click to elements underneath the floating element.
      # - **`attach_to`** (Symbol, Integer) - one of `:none`, `:parent`, `:element_with_id`, `:root` (see {FloatingAttachToElement}). Controls which element a floating element is "attached" to (i.e. relative offset from).
      #   - `:none` (default) - Disables floating for this element.
      #   - `:parent` - Attaches this floating element to its parent, positioned based on the `attach_points` and `offset` fields.
      #   - `:element_with_id` - Attaches this floating element to an element with a specific ID, specified with the `parent_id` field. positioned based on the `attach_points` and `offset` fields.
      #   - `:root` - Attaches this floating element to the root of the layout, which combined with the `offset` field provides functionality similar to "absolute positioning".
      # - **`clip_to`** (Symbol, Integer) - one of `:none`, `:attached_parent` (see {FloatingClipToElement}). Controls whether or not a floating element is clipped to the same clipping rectangle as the element it's attached to.
      #   - `:none` (default) - The floating element does not inherit clipping.
      #   - `:attached_parent` - The floating element is clipped to the same clipping rectangle as the element it's attached to.
      class FloatingElementConfig < Clayrb::Core::Struct; end

      # Controls various settings related to custom elements.
      #
      # C type: `Clay_CustomElementConfig`.
      #
      # ## Keys
      #
      # - **`custom_data`** (Object) - any Ruby object; passed through clay unchanged. A transparent pointer through which you can pass custom data to the renderer.
      #   Generates CUSTOM render commands.
      class CustomElementConfig < Clayrb::Core::Struct; end

      # Controls the axis on which an element switches to "scrolling", which clips the contents and allows scrolling in that direction.
      #
      # C type: `Clay_ClipElementConfig`.
      #
      # ## Keys
      #
      # - **`horizontal`** (Boolean) - Clip overflowing elements on the X axis.
      # - **`vertical`** (Boolean) - Clip overflowing elements on the Y axis.
      # - **`child_offset`** (Hash, Structs::Vector2, Array, Numeric) - see {Structs::Vector2}. Offsets the x,y positions of all child elements. Used primarily for scrolling containers.
      class ClipElementConfig < Clayrb::Core::Struct; end

      # Controls the widths of individual element borders.
      #
      # C type: `Clay_BorderWidth`. Also accepts an Array of up to 5 values in field order (`[left, right, top, bottom, between_children]`) or a single Numeric for every field.
      #
      # ## Keys
      #
      # - **`left`** (Integer) - 0..65535
      # - **`right`** (Integer) - 0..65535
      # - **`top`** (Integer) - 0..65535
      # - **`bottom`** (Integer) - 0..65535
      # - **`between_children`** (Integer) - 0..65535. Creates borders between each child element, depending on the `layout_direction`.
      #   e.g. for LEFT_TO_RIGHT, borders will be vertical lines, and for TOP_TO_BOTTOM borders will be horizontal lines.
      #   `between_children` borders will result in individual RECTANGLE render commands being generated.
      class BorderWidth < Clayrb::Core::Struct; end

      # Controls settings related to element borders.
      #
      # C type: `Clay_BorderElementConfig`.
      #
      # ## Keys
      #
      # - **`color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. Controls the color of all borders with width > 0. Conventionally represented as 0-255, but interpretation is up to the renderer.
      # - **`width`** (Hash, Structs::BorderWidth, Array, Numeric) - see {Structs::BorderWidth}. Controls the widths of individual borders. At least one of these should be > 0 for a BORDER render command to be generated.
      class BorderElementConfig < Clayrb::Core::Struct; end

      # Render command data when commandType == `:text`
      #
      # C type: `Clay_TextRenderData`.
      #
      # ## Keys
      #
      # - **`string_contents`** (String) *(output only)* - A string slice containing the text to be rendered.
      #   Note: this is not guaranteed to be null terminated.
      # - **`text_color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. Conventionally represented as 0-255 for each channel, but interpretation is up to the renderer.
      # - **`font_id`** (Integer) - 0..65535. An integer representing the font to use to render this text, transparently passed through from the text declaration.
      # - **`font_size`** (Integer) - 0..65535
      # - **`letter_spacing`** (Integer) - 0..65535. Specifies the extra whitespace gap in pixels between each character.
      # - **`line_height`** (Integer) - 0..65535. The height of the bounding box for this line of text.
      class TextRenderData < Clayrb::Core::Struct; end

      # Render command data when commandType == `:rectangle`
      #
      # C type: `Clay_RectangleRenderData`.
      #
      # ## Keys
      #
      # - **`background_color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. The solid background color to fill this rectangle with. Conventionally represented as 0-255 for each channel, but interpretation is up to the renderer.
      # - **`corner_radius`** (Hash, Structs::CornerRadius, Array, Numeric) - see {Structs::CornerRadius}. Controls the "radius", or corner rounding of elements, including rectangles, borders and images.
      #   The rounding is determined by drawing a circle inset into the element corner by (radius, radius) pixels.
      class RectangleRenderData < Clayrb::Core::Struct; end

      # Render command data when commandType == `:image`
      #
      # C type: `Clay_ImageRenderData`.
      #
      # ## Keys
      #
      # - **`background_color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. The tint color for this image. Note that the default value is 0,0,0,0 and should likely be interpreted
      #   as "untinted".
      #   Conventionally represented as 0-255 for each channel, but interpretation is up to the renderer.
      # - **`corner_radius`** (Hash, Structs::CornerRadius, Array, Numeric) - see {Structs::CornerRadius}. Controls the "radius", or corner rounding of this image.
      #   The rounding is determined by drawing a circle inset into the element corner by (radius, radius) pixels.
      # - **`image_data`** (Object) - any Ruby object; passed through clay unchanged. A pointer transparently passed through from the original element definition, typically used to represent image data.
      class ImageRenderData < Clayrb::Core::Struct; end

      # Render command data when commandType == `:custom`
      #
      # C type: `Clay_CustomRenderData`.
      #
      # ## Keys
      #
      # - **`background_color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. Passed through from `background_color` in the original element declaration.
      #   Conventionally represented as 0-255 for each channel, but interpretation is up to the renderer.
      # - **`corner_radius`** (Hash, Structs::CornerRadius, Array, Numeric) - see {Structs::CornerRadius}. Controls the "radius", or corner rounding of this custom element.
      #   The rounding is determined by drawing a circle inset into the element corner by (radius, radius) pixels.
      # - **`custom_data`** (Object) - any Ruby object; passed through clay unchanged. A pointer transparently passed through from the original element definition.
      class CustomRenderData < Clayrb::Core::Struct; end

      # Render command data when commandType == `:scissor_start` || commandType == `:scissor_end`
      #
      # C type: `Clay_ClipRenderData`.
      #
      # ## Keys
      #
      # - **`horizontal`** (Boolean)
      # - **`vertical`** (Boolean)
      class ClipRenderData < Clayrb::Core::Struct; end

      # Render command data when commandType == `:border`
      #
      # C type: `Clay_BorderRenderData`.
      #
      # ## Keys
      #
      # - **`color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. Controls a shared color for all this element's borders.
      #   Conventionally represented as 0-255 for each channel, but interpretation is up to the renderer.
      # - **`corner_radius`** (Hash, Structs::CornerRadius, Array, Numeric) - see {Structs::CornerRadius}. Specifies the "radius", or corner rounding of this border element.
      #   The rounding is determined by drawing a circle inset into the element corner by (radius, radius) pixels.
      # - **`width`** (Hash, Structs::BorderWidth, Array, Numeric) - see {Structs::BorderWidth}. Controls individual border side widths.
      class BorderRenderData < Clayrb::Core::Struct; end

      # Data representing the current internal state of a scrolling element.
      #
      # C type: `Clay_ScrollContainerData`.
      #
      # ## Keys
      #
      # - **`scroll_position`** (Hash) *(output only)* - see {Structs::Vector2}. Note: This is a pointer to the real internal scroll position, mutating it may cause a change in final layout.
      #   Intended for use with external functionality that modifies scroll position, such as scroll bars or auto scrolling.
      # - **`scroll_container_dimensions`** (Hash, Structs::Dimensions, Array, Numeric) - see {Structs::Dimensions}. The bounding box of the scroll element.
      # - **`content_dimensions`** (Hash, Structs::Dimensions, Array, Numeric) - see {Structs::Dimensions}. The outer dimensions of the inner scroll container content, including the padding of the parent scroll container.
      # - **`config`** (Hash, Structs::ClipElementConfig) - see {Structs::ClipElementConfig}. The config that was originally passed to the clip element.
      # - **`found`** (Boolean) - Indicates whether an actual scroll container matched the provided ID or if the default struct was returned.
      class ScrollContainerData < Clayrb::Core::Struct; end

      # Bounding box and other data for a specific UI element.
      #
      # C type: `Clay_ElementData`.
      #
      # ## Keys
      #
      # - **`bounding_box`** (Hash, Structs::BoundingBox, Array, Numeric) - see {Structs::BoundingBox}. The rectangle that encloses this UI element, with the position relative to the root of the layout.
      # - **`found`** (Boolean) - Indicates whether an actual Element matched the provided ID or if the default struct was returned.
      class ElementData < Clayrb::Core::Struct; end

      # C type: `Clay_RenderCommand`.
      #
      # ## Keys
      #
      # - **`bounding_box`** (Hash, Structs::BoundingBox, Array, Numeric) - see {Structs::BoundingBox}. A rectangular box that fully encloses this UI element, with the position relative to the root of the layout.
      # - **`render_data`** (Hash) - a Hash with exactly one key: `rectangle` ({Structs::RectangleRenderData}), `text` ({Structs::TextRenderData}), `image` ({Structs::ImageRenderData}), `custom` ({Structs::CustomRenderData}), `border` ({Structs::BorderRenderData}), `clip` ({Structs::ClipRenderData}). A struct union containing data specific to this command's commandType.
      # - **`user_data`** (Object) - any Ruby object; passed through clay unchanged. A pointer transparently passed through from the original element declaration.
      # - **`id`** (Integer) - 0..4294967295. The id of this element, transparently passed through from the original element declaration.
      # - **`z_index`** (Integer) - -32768..32767. The z order required for drawing this command correctly.
      #   Note: the render command array is already sorted in ascending order, and will produce correct results if drawn in naive order.
      #   This field is intended for use in batching renderers for improved performance.
      # - **`command_type`** (Symbol, Integer) - one of `:none`, `:rectangle`, `:border`, `:text`, `:image`, `:scissor_start`, `:scissor_end`, `:custom` (see {RenderCommandType}). Specifies how to handle rendering of this command.
      #   - `:rectangle` - The renderer should draw a solid color rectangle.
      #   - `:border` - The renderer should draw a colored border inset into the bounding box.
      #   - `:text` - The renderer should draw text.
      #   - `:image` - The renderer should draw an image.
      #   - `:scissor_start` - The renderer should begin clipping all future draw commands, only rendering content that falls within the provided boundingBox.
      #   - `:scissor_end` - The renderer should finish any previously active clipping, and begin rendering elements in full again.
      #   - `:custom` - The renderer should provide a custom implementation for handling this render command based on its `custom_data`
      class RenderCommand < Clayrb::Core::Struct; end

      # Information on the current state of pointer interactions this frame.
      #
      # C type: `Clay_PointerData`.
      #
      # ## Keys
      #
      # - **`position`** (Hash, Structs::Vector2, Array, Numeric) - see {Structs::Vector2}. The position of the mouse / touch / pointer relative to the root of the layout.
      # - **`state`** (Symbol, Integer) - one of `:pressed_this_frame`, `:pressed`, `:released_this_frame`, `:released` (see {PointerDataInteractionState}). Represents the current state of interaction with clay this frame.
      #   - `:pressed_this_frame` - A left mouse click, or touch occurred this frame.
      #   - `:pressed` - The left mouse button click or touch happened at some point in the past, and is still currently held down this frame.
      #   - `:released_this_frame` - The left mouse button click or touch was released this frame.
      #   - `:released` - The left mouse button click or touch is not currently down / was released at some point in the past.
      class PointerData < Clayrb::Core::Struct; end

      # Everything about one element: id, layout, colors, and the optional image/floating/clip/border/custom behaviours. This is what {Raw.configure_open_element} takes (the C `CLAY({...})` macro's argument).
      #
      # C type: `Clay_ElementDeclaration`.
      #
      # ## Keys
      #
      # - **`id`** (Hash, Structs::ElementId) - see {Structs::ElementId}. Primarily created via the `CLAY_ID`(), `CLAY_IDI`(), `CLAY_ID_LOCAL`() and `CLAY_IDI_LOCAL`() macros.
      #   Represents a hashed string ID used for identifying and finding specific clay UI elements, required by functions such as {Raw.pointer_over} and {Raw.get_element_data}.
      # - **`layout`** (Hash, Structs::LayoutConfig) - see {Structs::LayoutConfig}. Controls various settings that affect the size and position of an element, as well as the sizes and positions of any child elements.
      # - **`background_color`** (Hash, Structs::Color, Array, Numeric) - see {Structs::Color}. Controls the background color of the resulting element.
      #   By convention specified as 0-255, but interpretation is up to the renderer.
      #   If no other config is specified, `background_color` will generate a RECTANGLE render command, otherwise it will be passed as a property to IMAGE or CUSTOM render commands.
      # - **`corner_radius`** (Hash, Structs::CornerRadius, Array, Numeric) - see {Structs::CornerRadius}. Controls the "radius", or corner rounding of elements, including rectangles, borders and images.
      # - **`aspect_ratio`** (Hash, Structs::AspectRatioElementConfig, Array, Numeric) - see {Structs::AspectRatioElementConfig}. Controls settings related to aspect ratio scaling.
      # - **`image`** (Hash, Structs::ImageElementConfig) - see {Structs::ImageElementConfig}. Controls settings related to image elements.
      # - **`floating`** (Hash, Structs::FloatingElementConfig) - see {Structs::FloatingElementConfig}. Controls whether and how an element "floats", which means it layers over the top of other elements in z order, and doesn't affect the position and size of siblings or parent elements.
      #   Note: in order to activate floating, .floating.attachTo must be set to something other than the default value.
      # - **`custom`** (Hash, Structs::CustomElementConfig) - see {Structs::CustomElementConfig}. Used to create CUSTOM render commands, usually to render element types not supported by Clay.
      # - **`clip`** (Hash, Structs::ClipElementConfig) - see {Structs::ClipElementConfig}. Controls whether an element should clip its contents, as well as providing child x,y offset configuration for scrolling.
      # - **`border`** (Hash, Structs::BorderElementConfig) - see {Structs::BorderElementConfig}. Controls settings related to element borders, and will generate BORDER render commands.
      # - **`user_data`** (Object) - any Ruby object; passed through clay unchanged. A pointer that will be transparently passed through to resulting render commands.
      class ElementDeclaration < Clayrb::Core::Struct; end

      # Data to identify the error that clay has encountered.
      #
      # C type: `Clay_ErrorData`.
      #
      # ## Keys
      #
      # - **`error_type`** (Symbol, Integer) - one of `:text_measurement_function_not_provided`, `:arena_capacity_exceeded`, `:elements_capacity_exceeded`, `:text_measurement_capacity_exceeded`, `:duplicate_id`, `:floating_container_parent_not_found`, `:percentage_over_1`, `:internal_error` (see {ErrorType}). Represents the type of error clay encountered while computing layout.
      #   - `:text_measurement_function_not_provided` - A text measurement function wasn't provided using {Context#measure_text}, or the provided function was null.
      #   - `:arena_capacity_exceeded` - Clay attempted to allocate its internal data structures but ran out of space. The arena passed to {Context#initialize Context.new} was created with a capacity smaller than that required by {Raw.min_memory_size}.
      #   - `:elements_capacity_exceeded` - Clay ran out of capacity in its internal array for storing elements. This limit can be increased with `Context.new(max_element_count:)`.
      #   - `:text_measurement_capacity_exceeded` - Clay ran out of capacity in its internal array for storing elements. This limit can be increased with `Context.new(max_measure_text_cache_word_count:)`.
      #   - `:duplicate_id` - Two elements were declared with exactly the same ID within one layout.
      #   - `:floating_container_parent_not_found` - A floating element was declared using `CLAY_ATTACH_TO_ELEMENT_ID` and either an invalid `parent_id` was provided or no element with the provided `parent_id` was found.
      #   - `:percentage_over_1` - An element was declared that using `CLAY_SIZING_PERCENT` but the percentage value was over 1. Percentage values are expected to be in the 0-1 range.
      #   - `:internal_error` - Clay encountered an internal error. It would be wonderful if you could report this so we can fix it!
      # - **`error_text`** (String, Symbol) - A string containing human-readable error text that explains the error in more detail.
      # - **`user_data`** (Object) - any Ruby object; passed through clay unchanged. A transparent pointer passed through from when the error handler was first provided.
      class ErrorData < Clayrb::Core::Struct; end

    end

    # Controls the direction in which child elements will be automatically laid out.
    #
    # C enum: `Clay_LayoutDirection`. Wherever this enum is accepted, pass the Symbol (`:left_to_right`, `:top_to_bottom`) or the Integer constant below. Values clay returns come back as Symbols.
    module LayoutDirection
      # `:left_to_right` (`CLAY_LEFT_TO_RIGHT`) - (Default) Lays out child elements from left to right with increasing x.
      LEFT_TO_RIGHT = 0
      # `:top_to_bottom` (`CLAY_TOP_TO_BOTTOM`) - Lays out child elements from top to bottom with increasing y.
      TOP_TO_BOTTOM = 1
      # Symbol => Integer for every value, e.g. `LayoutDirection::VALUES[:left_to_right]`.
      VALUES = { left_to_right: 0, top_to_bottom: 1 }.freeze
    end

    # Controls the alignment along the x axis (horizontal) of child elements.
    #
    # C enum: `Clay_LayoutAlignmentX`. Wherever this enum is accepted, pass the Symbol (`:left`, `:right`, `:center`) or the Integer constant below. Values clay returns come back as Symbols.
    module LayoutAlignmentX
      # `:left` (`CLAY_ALIGN_X_LEFT`) - (Default) Aligns child elements to the left hand side of this element, offset by padding.width.left
      LEFT = 0
      # `:right` (`CLAY_ALIGN_X_RIGHT`) - Aligns child elements to the right hand side of this element, offset by padding.width.right
      RIGHT = 1
      # `:center` (`CLAY_ALIGN_X_CENTER`) - Aligns child elements horizontally to the center of this element
      CENTER = 2
      # Symbol => Integer for every value, e.g. `LayoutAlignmentX::VALUES[:left]`.
      VALUES = { left: 0, right: 1, center: 2 }.freeze
    end

    # Controls the alignment along the y axis (vertical) of child elements.
    #
    # C enum: `Clay_LayoutAlignmentY`. Wherever this enum is accepted, pass the Symbol (`:top`, `:bottom`, `:center`) or the Integer constant below. Values clay returns come back as Symbols.
    module LayoutAlignmentY
      # `:top` (`CLAY_ALIGN_Y_TOP`) - (Default) Aligns child elements to the top of this element, offset by padding.width.top
      TOP = 0
      # `:bottom` (`CLAY_ALIGN_Y_BOTTOM`) - Aligns child elements to the bottom of this element, offset by padding.width.bottom
      BOTTOM = 1
      # `:center` (`CLAY_ALIGN_Y_CENTER`) - Aligns child elements vertically to the center of this element
      CENTER = 2
      # Symbol => Integer for every value, e.g. `LayoutAlignmentY::VALUES[:top]`.
      VALUES = { top: 0, bottom: 1, center: 2 }.freeze
    end

    # Controls how the element takes up space inside its parent container.
    #
    # C enum: `Clay__SizingType`. Wherever this enum is accepted, pass the Symbol (`:fit`, `:grow`, `:percent`, `:fixed`) or the Integer constant below. Values clay returns come back as Symbols.
    module SizingType
      # `:fit` (`CLAY__SIZING_TYPE_FIT`) - (default) Wraps tightly to the size of the element's contents.
      FIT = 0
      # `:grow` (`CLAY__SIZING_TYPE_GROW`) - Expands along this axis to fill available space in the parent element, sharing it with other GROW elements.
      GROW = 1
      # `:percent` (`CLAY__SIZING_TYPE_PERCENT`) - Expects 0-1 range. Clamps the axis size to a percent of the parent container's axis size minus padding and child gaps.
      PERCENT = 2
      # `:fixed` (`CLAY__SIZING_TYPE_FIXED`) - Clamps the axis size to an exact size in pixels.
      FIXED = 3
      # Symbol => Integer for every value, e.g. `SizingType::VALUES[:fit]`.
      VALUES = { fit: 0, grow: 1, percent: 2, fixed: 3 }.freeze
    end

    # Controls how text "wraps", that is how it is broken into multiple lines when there is insufficient horizontal space.
    #
    # C enum: `Clay_TextElementConfigWrapMode`. Wherever this enum is accepted, pass the Symbol (`:words`, `:newlines`, `:none`) or the Integer constant below. Values clay returns come back as Symbols.
    module TextElementConfigWrapMode
      # `:words` (`CLAY_TEXT_WRAP_WORDS`) - (default) breaks on whitespace characters.
      WORDS = 0
      # `:newlines` (`CLAY_TEXT_WRAP_NEWLINES`) - Don't break on space characters, only on newlines.
      NEWLINES = 1
      # `:none` (`CLAY_TEXT_WRAP_NONE`) - Disable text wrapping entirely.
      NONE = 2
      # Symbol => Integer for every value, e.g. `TextElementConfigWrapMode::VALUES[:words]`.
      VALUES = { words: 0, newlines: 1, none: 2 }.freeze
    end

    # Controls how wrapped lines of text are horizontally aligned within the outer text bounding box.
    #
    # C enum: `Clay_TextAlignment`. Wherever this enum is accepted, pass the Symbol (`:left`, `:center`, `:right`) or the Integer constant below. Values clay returns come back as Symbols.
    module TextAlignment
      # `:left` (`CLAY_TEXT_ALIGN_LEFT`) - (default) Horizontally aligns wrapped lines of text to the left hand side of their bounding box.
      LEFT = 0
      # `:center` (`CLAY_TEXT_ALIGN_CENTER`) - Horizontally aligns wrapped lines of text to the center of their bounding box.
      CENTER = 1
      # `:right` (`CLAY_TEXT_ALIGN_RIGHT`) - Horizontally aligns wrapped lines of text to the right hand side of their bounding box.
      RIGHT = 2
      # Symbol => Integer for every value, e.g. `TextAlignment::VALUES[:left]`.
      VALUES = { left: 0, center: 1, right: 2 }.freeze
    end

    # Controls where a floating element is offset relative to its parent element.
    # Note: see https://github.com/user-attachments/assets/b8c6dfaa-c1b1-41a4-be55-013473e4a6ce for a visual explanation.
    #
    # C enum: `Clay_FloatingAttachPointType`. Wherever this enum is accepted, pass the Symbol (`:left_top`, `:left_center`, `:left_bottom`, `:center_top`, `:center_center`, `:center_bottom`, `:right_top`, `:right_center`, `:right_bottom`) or the Integer constant below. Values clay returns come back as Symbols.
    module FloatingAttachPointType
      # `:left_top` (`CLAY_ATTACH_POINT_LEFT_TOP`)
      LEFT_TOP = 0
      # `:left_center` (`CLAY_ATTACH_POINT_LEFT_CENTER`)
      LEFT_CENTER = 1
      # `:left_bottom` (`CLAY_ATTACH_POINT_LEFT_BOTTOM`)
      LEFT_BOTTOM = 2
      # `:center_top` (`CLAY_ATTACH_POINT_CENTER_TOP`)
      CENTER_TOP = 3
      # `:center_center` (`CLAY_ATTACH_POINT_CENTER_CENTER`)
      CENTER_CENTER = 4
      # `:center_bottom` (`CLAY_ATTACH_POINT_CENTER_BOTTOM`)
      CENTER_BOTTOM = 5
      # `:right_top` (`CLAY_ATTACH_POINT_RIGHT_TOP`)
      RIGHT_TOP = 6
      # `:right_center` (`CLAY_ATTACH_POINT_RIGHT_CENTER`)
      RIGHT_CENTER = 7
      # `:right_bottom` (`CLAY_ATTACH_POINT_RIGHT_BOTTOM`)
      RIGHT_BOTTOM = 8
      # Symbol => Integer for every value, e.g. `FloatingAttachPointType::VALUES[:left_top]`.
      VALUES = { left_top: 0, left_center: 1, left_bottom: 2, center_top: 3, center_center: 4, center_bottom: 5, right_top: 6, right_center: 7, right_bottom: 8 }.freeze
    end

    # Controls how mouse pointer events like hover and click are captured or passed through to elements underneath a floating element.
    #
    # C enum: `Clay_PointerCaptureMode`. Wherever this enum is accepted, pass the Symbol (`:capture`, `:passthrough`) or the Integer constant below. Values clay returns come back as Symbols.
    module PointerCaptureMode
      # `:capture` (`CLAY_POINTER_CAPTURE_MODE_CAPTURE`) - (default) "Capture" the pointer event and don't allow events like hover and click to pass through to elements underneath.
      CAPTURE = 0
      # `:passthrough` (`CLAY_POINTER_CAPTURE_MODE_PASSTHROUGH`) - Transparently pass through pointer events like hover and click to elements underneath the floating element.
      PASSTHROUGH = 1
      # Symbol => Integer for every value, e.g. `PointerCaptureMode::VALUES[:capture]`.
      VALUES = { capture: 0, passthrough: 1 }.freeze
    end

    # Controls which element a floating element is "attached" to (i.e. relative offset from).
    #
    # C enum: `Clay_FloatingAttachToElement`. Wherever this enum is accepted, pass the Symbol (`:none`, `:parent`, `:element_with_id`, `:root`) or the Integer constant below. Values clay returns come back as Symbols.
    module FloatingAttachToElement
      # `:none` (`CLAY_ATTACH_TO_NONE`) - (default) Disables floating for this element.
      NONE = 0
      # `:parent` (`CLAY_ATTACH_TO_PARENT`) - Attaches this floating element to its parent, positioned based on the `attach_points` and `offset` fields.
      PARENT = 1
      # `:element_with_id` (`CLAY_ATTACH_TO_ELEMENT_WITH_ID`) - Attaches this floating element to an element with a specific ID, specified with the `parent_id` field. positioned based on the `attach_points` and `offset` fields.
      ELEMENT_WITH_ID = 2
      # `:root` (`CLAY_ATTACH_TO_ROOT`) - Attaches this floating element to the root of the layout, which combined with the `offset` field provides functionality similar to "absolute positioning".
      ROOT = 3
      # Symbol => Integer for every value, e.g. `FloatingAttachToElement::VALUES[:none]`.
      VALUES = { none: 0, parent: 1, element_with_id: 2, root: 3 }.freeze
    end

    # Controls whether or not a floating element is clipped to the same clipping rectangle as the element it's attached to.
    #
    # C enum: `Clay_FloatingClipToElement`. Wherever this enum is accepted, pass the Symbol (`:none`, `:attached_parent`) or the Integer constant below. Values clay returns come back as Symbols.
    module FloatingClipToElement
      # `:none` (`CLAY_CLIP_TO_NONE`) - (default) - The floating element does not inherit clipping.
      NONE = 0
      # `:attached_parent` (`CLAY_CLIP_TO_ATTACHED_PARENT`) - The floating element is clipped to the same clipping rectangle as the element it's attached to.
      ATTACHED_PARENT = 1
      # Symbol => Integer for every value, e.g. `FloatingClipToElement::VALUES[:none]`.
      VALUES = { none: 0, attached_parent: 1 }.freeze
    end

    # Used by renderers to determine specific handling for each render command.
    #
    # C enum: `Clay_RenderCommandType`. Wherever this enum is accepted, pass the Symbol (`:none`, `:rectangle`, `:border`, `:text`, `:image`, `:scissor_start`, `:scissor_end`, `:custom`) or the Integer constant below. Values clay returns come back as Symbols.
    module RenderCommandType
      # `:none` (`CLAY_RENDER_COMMAND_TYPE_NONE`) - This command type should be skipped.
      NONE = 0
      # `:rectangle` (`CLAY_RENDER_COMMAND_TYPE_RECTANGLE`) - The renderer should draw a solid color rectangle.
      RECTANGLE = 1
      # `:border` (`CLAY_RENDER_COMMAND_TYPE_BORDER`) - The renderer should draw a colored border inset into the bounding box.
      BORDER = 2
      # `:text` (`CLAY_RENDER_COMMAND_TYPE_TEXT`) - The renderer should draw text.
      TEXT = 3
      # `:image` (`CLAY_RENDER_COMMAND_TYPE_IMAGE`) - The renderer should draw an image.
      IMAGE = 4
      # `:scissor_start` (`CLAY_RENDER_COMMAND_TYPE_SCISSOR_START`) - The renderer should begin clipping all future draw commands, only rendering content that falls within the provided boundingBox.
      SCISSOR_START = 5
      # `:scissor_end` (`CLAY_RENDER_COMMAND_TYPE_SCISSOR_END`) - The renderer should finish any previously active clipping, and begin rendering elements in full again.
      SCISSOR_END = 6
      # `:custom` (`CLAY_RENDER_COMMAND_TYPE_CUSTOM`) - The renderer should provide a custom implementation for handling this render command based on its `custom_data`
      CUSTOM = 7
      # Symbol => Integer for every value, e.g. `RenderCommandType::VALUES[:none]`.
      VALUES = { none: 0, rectangle: 1, border: 2, text: 3, image: 4, scissor_start: 5, scissor_end: 6, custom: 7 }.freeze
    end

    # Represents the current state of interaction with clay this frame.
    #
    # C enum: `Clay_PointerDataInteractionState`. Wherever this enum is accepted, pass the Symbol (`:pressed_this_frame`, `:pressed`, `:released_this_frame`, `:released`) or the Integer constant below. Values clay returns come back as Symbols.
    module PointerDataInteractionState
      # `:pressed_this_frame` (`CLAY_POINTER_DATA_PRESSED_THIS_FRAME`) - A left mouse click, or touch occurred this frame.
      PRESSED_THIS_FRAME = 0
      # `:pressed` (`CLAY_POINTER_DATA_PRESSED`) - The left mouse button click or touch happened at some point in the past, and is still currently held down this frame.
      PRESSED = 1
      # `:released_this_frame` (`CLAY_POINTER_DATA_RELEASED_THIS_FRAME`) - The left mouse button click or touch was released this frame.
      RELEASED_THIS_FRAME = 2
      # `:released` (`CLAY_POINTER_DATA_RELEASED`) - The left mouse button click or touch is not currently down / was released at some point in the past.
      RELEASED = 3
      # Symbol => Integer for every value, e.g. `PointerDataInteractionState::VALUES[:pressed_this_frame]`.
      VALUES = { pressed_this_frame: 0, pressed: 1, released_this_frame: 2, released: 3 }.freeze
    end

    # Represents the type of error clay encountered while computing layout.
    #
    # C enum: `Clay_ErrorType`. Wherever this enum is accepted, pass the Symbol (`:text_measurement_function_not_provided`, `:arena_capacity_exceeded`, `:elements_capacity_exceeded`, `:text_measurement_capacity_exceeded`, `:duplicate_id`, `:floating_container_parent_not_found`, `:percentage_over_1`, `:internal_error`) or the Integer constant below. Values clay returns come back as Symbols.
    module ErrorType
      # `:text_measurement_function_not_provided` (`CLAY_ERROR_TYPE_TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED`) - A text measurement function wasn't provided using {Context#measure_text}, or the provided function was null.
      TEXT_MEASUREMENT_FUNCTION_NOT_PROVIDED = 0
      # `:arena_capacity_exceeded` (`CLAY_ERROR_TYPE_ARENA_CAPACITY_EXCEEDED`) - Clay attempted to allocate its internal data structures but ran out of space.
      # The arena passed to {Context#initialize Context.new} was created with a capacity smaller than that required by {Raw.min_memory_size}.
      ARENA_CAPACITY_EXCEEDED = 1
      # `:elements_capacity_exceeded` (`CLAY_ERROR_TYPE_ELEMENTS_CAPACITY_EXCEEDED`) - Clay ran out of capacity in its internal array for storing elements. This limit can be increased with `Context.new(max_element_count:)`.
      ELEMENTS_CAPACITY_EXCEEDED = 2
      # `:text_measurement_capacity_exceeded` (`CLAY_ERROR_TYPE_TEXT_MEASUREMENT_CAPACITY_EXCEEDED`) - Clay ran out of capacity in its internal array for storing elements. This limit can be increased with `Context.new(max_measure_text_cache_word_count:)`.
      TEXT_MEASUREMENT_CAPACITY_EXCEEDED = 3
      # `:duplicate_id` (`CLAY_ERROR_TYPE_DUPLICATE_ID`) - Two elements were declared with exactly the same ID within one layout.
      DUPLICATE_ID = 4
      # `:floating_container_parent_not_found` (`CLAY_ERROR_TYPE_FLOATING_CONTAINER_PARENT_NOT_FOUND`) - A floating element was declared using `CLAY_ATTACH_TO_ELEMENT_ID` and either an invalid `parent_id` was provided or no element with the provided `parent_id` was found.
      FLOATING_CONTAINER_PARENT_NOT_FOUND = 5
      # `:percentage_over_1` (`CLAY_ERROR_TYPE_PERCENTAGE_OVER_1`) - An element was declared that using `CLAY_SIZING_PERCENT` but the percentage value was over 1. Percentage values are expected to be in the 0-1 range.
      PERCENTAGE_OVER_1 = 6
      # `:internal_error` (`CLAY_ERROR_TYPE_INTERNAL_ERROR`) - Clay encountered an internal error. It would be wonderful if you could report this so we can fix it!
      INTERNAL_ERROR = 7
      # Symbol => Integer for every value, e.g. `ErrorType::VALUES[:text_measurement_function_not_provided]`.
      VALUES = { text_measurement_function_not_provided: 0, arena_capacity_exceeded: 1, elements_capacity_exceeded: 2, text_measurement_capacity_exceeded: 3, duplicate_id: 4, floating_container_parent_not_found: 5, percentage_over_1: 6, internal_error: 7 }.freeze
    end
  end
end
