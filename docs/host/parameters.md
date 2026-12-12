# Parameters

## Identifiers

Parameter IDs run from 1 to 9999. A generator must not use 300, 301 or 302: Motion reserves them for its own generator parameters and logs "Attempting to create parameter with id 300-302 in an FxGenerator. This is not supported due to legacy architecture issues", adding that it will become a failure.

Verified: the message is in Motion 7.0's binary (2026-12-11). The 1 to 9999 range is from the SDK.

## String parameters are not animated

`-getStringParameterValue:fromParameter:` takes no time, so a string parameter has one value for the whole clip. Anything that needs keyframes has to be another parameter type or a custom parameter.

From the SDK: `FxParameterAPI.h`, `FxParameterRetrievalAPI_v6`.

The same goes for behaviours: a plugin reads its stored string, never a behaviour's output at a time. Motion's Link behaviour also treats an FxPlug string parameter as a number channel rather than as text. Linked to or from a Motion text layer's Text it adds "Text min" and "Text max" range channels and a clamp, and neither direction carries the words. Link does copy text between two Motion text layers. So a Motion text layer cannot feed a plugin's text, or take it, to give a title the clip name FCP builds from text layers (registration.md).

Verified: Motion 7.0 on macOS 27.2.1 (2026-12-11), Link from a text layer's Text (`./2/369`) to Text · KF's Text (`./2/1/1`) and the reverse, saved in a project and checked in the canvas.

## Plugin parameters in FCPXML

Final Cut Pro exports a plugin title's parameters as `<param>` elements on its `<title>`, keyed by a path that ends in the plugin's own parameter ID: `key="9999/103028/103069/2/1/4"` is Text's Size (ID 4). The middle numbers are object IDs inside the Motion template, so they are fixed by the template, not by FCP. Only parameters that differ from their defaults are written.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11), Text published by hand as a title. Position, Size and Width were exported with their values. The Text string parameter (ID 1) was not exported, even after its value was changed in the inspector.

Import, tested with one hand-written FCPXML per parameter type on the same template (FCP 13.0, macOS 27.2.1, 2026-12-11):

| Parameter | `<param>` written | Result |
|---|---|---|
| String (Text, ID 1) | `value="Set by FCPXML"` | Verified: imports and the title draws it, although FCP never exports it |
| Hidden string (Font Name, ID 7) | `value="Courier-Bold"` | Verified: imports, draws, and is kept after reopening the library, although the template does not publish it |
| Font menu (Font, ID 3) | `value="Courier"` | Verified: FCP crashes in `-[FFXMLImporter(ParameterImport) setChannel:valueString:auxValueString:…]` at `OZChannel::setInitialValue(double, bool)`, reading a null channel, every time |
| Float, colour, keyframed float | Size, Color, Size keyframes | Imported without crashing; whether each title shows its value was not recorded |

Export crashes the same way: with a font other than the default picked on a Text title, File > Export XML crashes FCP in `-[CHChannelBase(ParameterExport) newValueStringPairFromChannel:withKeyframe:isRadians:isDefault:]` → `CopyChannelDoubleAtKeyframe` → `OZChannel::getInitialValue()`, reading the same null channel. FCP's FCPXML code treats an FxPlug font menu as a number channel, in both directions. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11). With the default font the parameter is skipped and export works.

So a plugin's text can travel into FCP by FCPXML but not back out, and a plugin must not use a font menu at all: once a font is picked, the project can no longer be exported or imported as FCPXML. A file that crashes the importer crashes FCP, so test new forms in a project with nothing unsaved.

## Font menu values

`-addFontMenuWithName:parameterID:fontName:parameterFlags:` takes a font name as its default, and `-getFontName:fromParameter:atTime:` returns "the family and typeface" as one string. The header does not say whether that is a PostScript name, a full name such as "Helvetica Neue Bold", or a family.

From the SDK: `FxParameterAPI.h`. Text no longer uses a font menu (see above); it stores a PostScript name, and still accepts all three forms when it looks a face up (`Text/Text/Plugin/Layout/TextStyle.m`), falling back to the system font when nothing installed matches.

Verified: in Motion 7.0 on macOS 27.2.1 (2026-12-11), faces picked in the menu draw in that face through this matching, and "Helvetica Neue" is accepted as the default. Unverified: which of the three forms the host returns, and FCP 13.0.

## Colour parameter values

`-getRedValue:greenValue:blueValue:alphaValue:fromParameter:atTime:` returns 0 to 1 floats with straight alpha. The header names no colour space or transfer function.

From the SDK: `FxParameterAPI.h` and `FxTypes.h`. The host converts a colour parameter's values to its working colour space unless the parameter has `kFxParameterFlag_DONT_REMAP_COLORS`, which hands them back as they were set.

Verified: in Motion 7.0 on macOS 27.2.1 (2026-12-11), text filled with the remapped values unconverted matched a Motion rectangle given the same colour. Verified by the user in FCP (2026-12): with the values unconverted, a template's #111111 text came out #494949 and #FFCC00 came out #FFE700, a linear working space reading sRGB numbers as linear light.

Verified by the user in FCP (2026-12-12): converting colours into the output tile's `colorSpace` left them unchanged, so the tile's colour space does not say the buffer is linear.

Text now sets `kFxParameterFlag_DONT_REMAP_COLORS` on its hidden Color, keeps every colour as sRGB, decodes each with the sRGB curve when it renders, and encodes the result back only into an 8-bit output, as Mirage did (`Text/Text/Plugin/Render/TextChain.h`). Unverified: the result in FCP, wide-gamut HDR projects (the primaries are not converted), and Motion with the flag.

## Custom parameter classes

A custom parameter's value is decoded with secure coding through `classesForCustomParameterID:`, and the host asks whichever object it is calling back: the plugin or its on-screen control. Both must return the same classes, or a value written by one fails to decode in the other.

Verified: MagicMove's plugin and on-screen control share one class table for this reason (`MagicMove/MagicMove/Plugin/Core/Plugin.m` on the `magicmove-next` branch). Host versions were not recorded.

## Reading a parameter's keyframes

`FxKeyframeAPI_v3` lists a parameter's keyframes by index, each with its time and segment style but no value.

Verified in FCP (2026-12-12, from Text's log reading a title imported from FCPXML): the API listed all ten of the Word parameter's keyframes, but on a clock of its own. The clip started at 3606.000 on the render clock while its first keyframes came back at 7929.357, 7929.776 and 7930.076, their spacing 1.2 times the 0.35 and 0.25 seconds written. Reading the parameter at those times returned 1 for each, not the keyframes' values. The API was also missing in some calls.

Text therefore does not use it. It reads the Word parameter's value at times on the render's own clock, which `getFloatValue:fromParameter:atTime:` answers correctly, and has the value count the words so that rounding it down gives the word being said and halving the stretch before now finds when a word started (`Text/Text/Plugin/Core/TextState.m`). Unverified: that this reads the imported timings correctly in FCP.
