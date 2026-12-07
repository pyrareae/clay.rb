/*
 * GENERATED FILE - DO NOT EDIT.
 * Produced by gems/clayrb-core/tools/generate.rb from vendor/clay.h (0.14).
 * Change tools/overrides.rb or the generator and re-run `rake generate`.
 */
#ifndef CLAYRB_GENERATED_BINDINGS_H
#define CLAYRB_GENERATED_BINDINGS_H

#include <ruby.h>
#include "clay.h"

#define CLAYRB_CLAY_VERSION "0.14"

int clayrb_enum_from_ruby_Clay_LayoutDirection(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_LayoutDirection(int v);
int clayrb_enum_from_ruby_Clay_LayoutAlignmentX(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_LayoutAlignmentX(int v);
int clayrb_enum_from_ruby_Clay_LayoutAlignmentY(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_LayoutAlignmentY(int v);
int clayrb_enum_from_ruby_Clay__SizingType(VALUE v);
VALUE clayrb_enum_to_ruby_Clay__SizingType(int v);
int clayrb_enum_from_ruby_Clay_TextElementConfigWrapMode(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_TextElementConfigWrapMode(int v);
int clayrb_enum_from_ruby_Clay_TextAlignment(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_TextAlignment(int v);
int clayrb_enum_from_ruby_Clay_FloatingAttachPointType(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_FloatingAttachPointType(int v);
int clayrb_enum_from_ruby_Clay_PointerCaptureMode(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_PointerCaptureMode(int v);
int clayrb_enum_from_ruby_Clay_FloatingAttachToElement(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_FloatingAttachToElement(int v);
int clayrb_enum_from_ruby_Clay_FloatingClipToElement(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_FloatingClipToElement(int v);
int clayrb_enum_from_ruby_Clay_RenderCommandType(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_RenderCommandType(int v);
int clayrb_enum_from_ruby_Clay_PointerDataInteractionState(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_PointerDataInteractionState(int v);
int clayrb_enum_from_ruby_Clay_ErrorType(VALUE v);
VALUE clayrb_enum_to_ruby_Clay_ErrorType(int v);

void clayrb_from_ruby_Clay_Dimensions(VALUE v, Clay_Dimensions *out);
VALUE clayrb_to_ruby_Clay_Dimensions(const Clay_Dimensions *in);
void clayrb_from_ruby_Clay_Vector2(VALUE v, Clay_Vector2 *out);
VALUE clayrb_to_ruby_Clay_Vector2(const Clay_Vector2 *in);
void clayrb_from_ruby_Clay_Color(VALUE v, Clay_Color *out);
VALUE clayrb_to_ruby_Clay_Color(const Clay_Color *in);
void clayrb_from_ruby_Clay_BoundingBox(VALUE v, Clay_BoundingBox *out);
VALUE clayrb_to_ruby_Clay_BoundingBox(const Clay_BoundingBox *in);
void clayrb_from_ruby_Clay_ElementId(VALUE v, Clay_ElementId *out);
VALUE clayrb_to_ruby_Clay_ElementId(const Clay_ElementId *in);
void clayrb_from_ruby_Clay_CornerRadius(VALUE v, Clay_CornerRadius *out);
VALUE clayrb_to_ruby_Clay_CornerRadius(const Clay_CornerRadius *in);
void clayrb_from_ruby_Clay_ChildAlignment(VALUE v, Clay_ChildAlignment *out);
VALUE clayrb_to_ruby_Clay_ChildAlignment(const Clay_ChildAlignment *in);
void clayrb_from_ruby_Clay_SizingMinMax(VALUE v, Clay_SizingMinMax *out);
VALUE clayrb_to_ruby_Clay_SizingMinMax(const Clay_SizingMinMax *in);
void clayrb_from_ruby_Clay_SizingAxis(VALUE v, Clay_SizingAxis *out);
VALUE clayrb_to_ruby_Clay_SizingAxis(const Clay_SizingAxis *in);
void clayrb_from_ruby_Clay_Sizing(VALUE v, Clay_Sizing *out);
VALUE clayrb_to_ruby_Clay_Sizing(const Clay_Sizing *in);
void clayrb_from_ruby_Clay_Padding(VALUE v, Clay_Padding *out);
VALUE clayrb_to_ruby_Clay_Padding(const Clay_Padding *in);
void clayrb_from_ruby_Clay_LayoutConfig(VALUE v, Clay_LayoutConfig *out);
VALUE clayrb_to_ruby_Clay_LayoutConfig(const Clay_LayoutConfig *in);
void clayrb_from_ruby_Clay_TextElementConfig(VALUE v, Clay_TextElementConfig *out);
VALUE clayrb_to_ruby_Clay_TextElementConfig(const Clay_TextElementConfig *in);
void clayrb_from_ruby_Clay_AspectRatioElementConfig(VALUE v, Clay_AspectRatioElementConfig *out);
VALUE clayrb_to_ruby_Clay_AspectRatioElementConfig(const Clay_AspectRatioElementConfig *in);
void clayrb_from_ruby_Clay_ImageElementConfig(VALUE v, Clay_ImageElementConfig *out);
VALUE clayrb_to_ruby_Clay_ImageElementConfig(const Clay_ImageElementConfig *in);
void clayrb_from_ruby_Clay_FloatingAttachPoints(VALUE v, Clay_FloatingAttachPoints *out);
VALUE clayrb_to_ruby_Clay_FloatingAttachPoints(const Clay_FloatingAttachPoints *in);
void clayrb_from_ruby_Clay_FloatingElementConfig(VALUE v, Clay_FloatingElementConfig *out);
VALUE clayrb_to_ruby_Clay_FloatingElementConfig(const Clay_FloatingElementConfig *in);
void clayrb_from_ruby_Clay_CustomElementConfig(VALUE v, Clay_CustomElementConfig *out);
VALUE clayrb_to_ruby_Clay_CustomElementConfig(const Clay_CustomElementConfig *in);
void clayrb_from_ruby_Clay_ClipElementConfig(VALUE v, Clay_ClipElementConfig *out);
VALUE clayrb_to_ruby_Clay_ClipElementConfig(const Clay_ClipElementConfig *in);
void clayrb_from_ruby_Clay_BorderWidth(VALUE v, Clay_BorderWidth *out);
VALUE clayrb_to_ruby_Clay_BorderWidth(const Clay_BorderWidth *in);
void clayrb_from_ruby_Clay_BorderElementConfig(VALUE v, Clay_BorderElementConfig *out);
VALUE clayrb_to_ruby_Clay_BorderElementConfig(const Clay_BorderElementConfig *in);
void clayrb_from_ruby_Clay_TextRenderData(VALUE v, Clay_TextRenderData *out);
VALUE clayrb_to_ruby_Clay_TextRenderData(const Clay_TextRenderData *in);
void clayrb_from_ruby_Clay_RectangleRenderData(VALUE v, Clay_RectangleRenderData *out);
VALUE clayrb_to_ruby_Clay_RectangleRenderData(const Clay_RectangleRenderData *in);
void clayrb_from_ruby_Clay_ImageRenderData(VALUE v, Clay_ImageRenderData *out);
VALUE clayrb_to_ruby_Clay_ImageRenderData(const Clay_ImageRenderData *in);
void clayrb_from_ruby_Clay_CustomRenderData(VALUE v, Clay_CustomRenderData *out);
VALUE clayrb_to_ruby_Clay_CustomRenderData(const Clay_CustomRenderData *in);
void clayrb_from_ruby_Clay_ClipRenderData(VALUE v, Clay_ClipRenderData *out);
VALUE clayrb_to_ruby_Clay_ClipRenderData(const Clay_ClipRenderData *in);
void clayrb_from_ruby_Clay_BorderRenderData(VALUE v, Clay_BorderRenderData *out);
VALUE clayrb_to_ruby_Clay_BorderRenderData(const Clay_BorderRenderData *in);
void clayrb_from_ruby_Clay_RenderData(VALUE v, Clay_RenderData *out);
void clayrb_from_ruby_Clay_ScrollContainerData(VALUE v, Clay_ScrollContainerData *out);
VALUE clayrb_to_ruby_Clay_ScrollContainerData(const Clay_ScrollContainerData *in);
void clayrb_from_ruby_Clay_ElementData(VALUE v, Clay_ElementData *out);
VALUE clayrb_to_ruby_Clay_ElementData(const Clay_ElementData *in);
void clayrb_from_ruby_Clay_RenderCommand(VALUE v, Clay_RenderCommand *out);
VALUE clayrb_to_ruby_Clay_RenderCommand(const Clay_RenderCommand *in);
void clayrb_from_ruby_Clay_PointerData(VALUE v, Clay_PointerData *out);
VALUE clayrb_to_ruby_Clay_PointerData(const Clay_PointerData *in);
void clayrb_from_ruby_Clay_ElementDeclaration(VALUE v, Clay_ElementDeclaration *out);
VALUE clayrb_to_ruby_Clay_ElementDeclaration(const Clay_ElementDeclaration *in);
void clayrb_from_ruby_Clay_ErrorData(VALUE v, Clay_ErrorData *out);
VALUE clayrb_to_ruby_Clay_ErrorData(const Clay_ErrorData *in);

void clayrb_generated_init(VALUE mCore, VALUE mRaw);

#endif
