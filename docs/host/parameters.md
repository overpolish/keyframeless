# Parameters

## Identifiers

Parameter IDs run from 1 to 9999. A generator must not use 300, 301 or 302: Motion reserves them for its own generator parameters and logs "Attempting to create parameter with id 300-302 in an FxGenerator. This is not supported due to legacy architecture issues", adding that it will become a failure.

Verified: the message is in Motion 7.0's binary (2026-12-11). The 1 to 9999 range is from the SDK.

## String parameters are not animated

`-getStringParameterValue:fromParameter:` takes no time, so a string parameter has one value for the whole clip. Anything that needs keyframes has to be another parameter type or a custom parameter.

From the SDK: `FxParameterAPI.h`, `FxParameterRetrievalAPI_v6`.

## Plugin parameters in FCPXML

Final Cut Pro exports a plugin title's parameters as `<param>` elements on its `<title>`, keyed by a path that ends in the plugin's own parameter ID: `key="9999/103028/103069/2/1/4"` is Text's Size (ID 4). The middle numbers are object IDs inside the Motion template, so they are fixed by the template, not by FCP. Only parameters that differ from their defaults are written.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-11), Text published by hand as a title. Position, Size and Width were exported with their values. The Text string parameter (ID 1) was not exported, even after its value was changed in the inspector.

Unverified: whether FCPXML import sets a plugin's string parameter, other parameter types, and keyframes. Check with a hand-written FCPXML that sets each one.

## Font menu values

`-addFontMenuWithName:parameterID:fontName:parameterFlags:` takes a font name as its default, and `-getFontName:fromParameter:atTime:` returns "the family and typeface" as one string. The header does not say whether that is a PostScript name, a full name such as "Helvetica Neue Bold", or a family.

From the SDK: `FxParameterAPI.h`. Text matches the value against all three forms (`Text/Text/Plugin/Layout/TextStyle.m`) and falls back to the system font when nothing installed matches.

Verified: in Motion 7.0 on macOS 27.2.1 (2026-12-11), faces picked in the menu draw in that face through this matching, and "Helvetica Neue" is accepted as the default. Unverified: which of the three forms the host returns, and FCP 13.0.

## Colour parameter values

`-getRedValue:greenValue:blueValue:alphaValue:fromParameter:atTime:` returns 0 to 1 floats with straight alpha. The header names no colour space or transfer function.

From the SDK: `FxParameterAPI.h`. Text passes the values to the output unconverted (`Text/Text/Plugin/Render/TextRenderer.m`).

Verified: in Motion 7.0 on macOS 27.2.1 (2026-12-11), text filled this way matches a Motion rectangle given the same colour, so the values arrive in the space the output texture is in. Unverified: FCP 13.0, and whether the match was also checked in a wide-gamut HDR project.

## Custom parameter classes

A custom parameter's value is decoded with secure coding through `classesForCustomParameterID:`, and the host asks whichever object it is calling back: the plugin or its on-screen control. Both must return the same classes, or a value written by one fails to decode in the other.

Verified: MagicMove's plugin and on-screen control share one class table for this reason (`MagicMove/MagicMove/Plugin/Core/Plugin.m` on the `magicmove-next` branch). Host versions were not recorded.
