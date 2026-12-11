# Parameters

## Identifiers

Parameter IDs run from 1 to 9999. A generator must not use 300, 301 or 302: Motion reserves them for its own generator parameters and logs "Attempting to create parameter with id 300-302 in an FxGenerator. This is not supported due to legacy architecture issues", adding that it will become a failure.

Verified: the message is in Motion 7.0's binary (2026-12-11). The 1 to 9999 range is from the SDK.

## String parameters are not animated

`-getStringParameterValue:fromParameter:` takes no time, so a string parameter has one value for the whole clip. Anything that needs keyframes has to be another parameter type or a custom parameter.

From the SDK: `FxParameterAPI.h`, `FxParameterRetrievalAPI_v6`.

## Font menu values

`-addFontMenuWithName:parameterID:fontName:parameterFlags:` takes a font name as its default, and `-getFontName:fromParameter:atTime:` returns "the family and typeface" as one string. The header does not say whether that is a PostScript name, a full name such as "Helvetica Neue Bold", or a family.

From the SDK: `FxParameterAPI.h`. Unverified: which form Motion 7.0 and FCP 13.0 return, and whether a family name such as "Helvetica Neue" is accepted as the default. Text matches the value against all three forms (`Text/Text/Plugin/Layout/TextStyle.m`) and falls back to the system font when nothing installed matches. Check by picking several faces in the font menu and logging the value.

## Custom parameter classes

A custom parameter's value is decoded with secure coding through `classesForCustomParameterID:`, and the host asks whichever object it is calling back: the plugin or its on-screen control. Both must return the same classes, or a value written by one fails to decode in the other.

Verified: MagicMove's plugin and on-screen control share one class table for this reason (`MagicMove/MagicMove/Plugin/Core/Plugin.m` on the `magicmove-next` branch). Host versions were not recorded.
