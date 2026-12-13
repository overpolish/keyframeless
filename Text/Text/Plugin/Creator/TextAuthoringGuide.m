/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextAuthoringGuide.h"

#import "TextLayer.h"
#import "TextLookJSON.h"
#import "TextShaderLibrary.h"
#import "TextShaderVocabulary.h"
#import "TextStyleExchange.h"

static NSString *const TextAuthoringPreamble =
    @"You are changing a style for Text, a title plug-in for Final Cut Pro, as the user asks in their message.\n\n"
    @"Reply with the complete changed style in the exchange format described under \"The style as text\": the "
    @"`// #look` line and its JSON, then a `// #shader <name>` section for every layer whose `\"source\"` names one. "
    @"Put all of it in ONE code block and nothing else in that block. Keep everything the user did not ask to change, "
    @"keep bundled shaders by name where they do the job, and write a shader of the style's own only for what none of "
    @"them can do. Use only the inputs, helpers and directives listed below.\n\n---\n\n";

// A control as the reference lists it: its uniform, label, kind, range and
// default.
static NSString *TextControlLine(SSParameter *parameter) {
  simd_float4 v = parameter.defaultValue;
  NSString *kind, *value;
  switch (parameter.kind) {
    case SSParameterFloat:
      kind = [NSString stringWithFormat:@"float %g to %g", parameter.minimum, parameter.maximum];
      value = [NSString stringWithFormat:@"%g", v.x];
      break;
    case SSParameterInt:
      kind = [NSString stringWithFormat:@"int %g to %g", parameter.minimum, parameter.maximum];
      value = [NSString stringWithFormat:@"%g", v.x];
      break;
    case SSParameterBool:
      kind = @"bool";
      value = v.x > 0.5 ? @"true" : @"false";
      break;
    case SSParameterColor:
      kind = @"color";
      value = TextHexFromColour((TextColour){v.x, v.y, v.z, v.w});
      break;
    case SSParameterPoint:
      kind = @"point";
      value = [NSString stringWithFormat:@"[%g, %g]", v.x, v.y];
      break;
  }
  return [NSString stringWithFormat:@"  - `%@` (%@): %@, default %@", parameter.name, parameter.label, kind, value];
}

NSString *TextAuthoringDocument(NSString *guide, TextTemplate *style, NSArray<NSString *> *fonts) {
  NSMutableString *document = [NSMutableString stringWithString:TextAuthoringPreamble];
  [document appendString:guide];
  [document appendString:@"\n\n## Inputs and helpers\n\n"];
  NSMutableString *directives = [NSMutableString string];
  for (CECompletion *completion in TextShaderCompletions()) {
    if ([completion.detail isEqualToString:@"GLSL"]) continue;
    if ([completion.name hasPrefix:@"#"])
      [directives appendFormat:@"- `// %@`: %@\n", completion.insert, completion.detail];
    else
      [document appendFormat:@"- `%@`: %@\n", completion.name, completion.detail];
  }
  [document appendFormat:@"\n## Directives\n\n%@", directives];
  TextShaderLibrary *library = TextShaderLibrary.shared;
  [document appendString:@"\n## Bundled shaders\n\n"];
  for (NSString *identifier in library.identifiers) {
    [document appendFormat:@"- `%@`: %@\n", identifier, [library titleForShader:identifier]];
    for (SSParameter *parameter in [TextLayer layerWithShader:identifier].parameters)
      [document appendFormat:@"%@\n", TextControlLine(parameter)];
  }
  NSMutableOrderedSet<NSString *> *used = [NSMutableOrderedSet orderedSet];
  for (TextLayer *layer in style.look.layers)
    if (layer.shader) [used addObject:layer.shader];
  if (used.count) {
    [document appendString:@"\n## Code of the bundled shaders this style uses\n\nFor reference: the style names them, "
                           @"so do not copy them into sections unless one must change.\n"];
    for (NSString *identifier in used)
      [document appendFormat:@"\n### %@\n\n```glsl\n%@\n```\n", identifier, [library sourceForShader:identifier] ?: @""];
  }
  if (fonts.count) {
    [document appendString:@"\n## Fonts\n\nThese PostScript names are known to be there:"];
    for (NSString *font in fonts) [document appendFormat:@" `%@`", font];
    [document appendString:@".\n"];
  }
  [document appendFormat:@"\n## The style to change\n\n```\n%@```\n", TextStyleExchangeText(style)];
  return document;
}

NSString *TextAuthoringGuideText(void) {
  NSURL *url = [[NSBundle bundleForClass:TextShaderLibrary.class] URLForResource:@"authoring" withExtension:@"md"];
  return url ? [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:NULL] : nil;
}
