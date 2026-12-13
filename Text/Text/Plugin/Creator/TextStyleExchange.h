/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextTemplate.h"

NS_ASSUME_NONNULL_BEGIN

// A style as plain text, for an outside assistant to read and write: its
// manifest style (TextTemplate.h) as JSON after a `// #look` line, with each
// layer of its own naming a `// #shader <name>` section that follows, so
// GLSL never sits inside a JSON string, where escaping is where writers slip:
//
//   // #look
//   {"font": "Anton-Regular", "layers": [{"shader": "outline"},
//    {"source": "extrude", "values": {"uDepth": 0.3}}, {"shader": "face"}]}
//   // #shader extrude
//   // #title "Extrude"
//   void mainImage(out vec4 fragColor, in vec2 fragCoord) { ... }
//
// Bundled shaders stay named, so a style keeps the library's fixes to them.
NSString *TextStyleExchangeText(TextTemplate *style);

// The style in `text`, read leniently: from the first `// #look` line on,
// whatever surrounds it, such as chat or a Markdown code fence, the first JSON
// object after the marker, and its sections, a layer whose source names none
// keeping the name as code, which then fails to compile and says so. Named
// and numbered as `current`. Nil without a `// #look` line, as for code meant
// for the editor; nil with `problem` set when the JSON cannot be read.
TextTemplate *_Nullable TextStyleFromExchange(NSString *text, TextTemplate *current, NSString *_Nullable *_Nullable problem);

NS_ASSUME_NONNULL_END
