# Parameters

## Identifiers

Parameter IDs run from 1 to 9999. A generator must not use 300, 301 or 302: Motion reserves them for its own generator parameters and logs "Attempting to create parameter with id 300-302 in an FxGenerator. This is not supported due to legacy architecture issues", adding that it will become a failure.

Verified: the message is in Motion 7.0's binary (2026-12-11). The 1 to 9999 range is from the SDK.

## String parameters are not animated

`-getStringParameterValue:fromParameter:` takes no time, so a string parameter has one value for the whole clip. Anything that needs keyframes has to be another parameter type or a custom parameter.

From the SDK: `FxParameterAPI.h`, `FxParameterRetrievalAPI_v6`.

## Custom parameter classes

A custom parameter's value is decoded with secure coding through `classesForCustomParameterID:`, and the host asks whichever object it is calling back: the plugin or its on-screen control. Both must return the same classes, or a value written by one fails to decode in the other.

Verified: MagicMove's plugin and on-screen control share one class table for this reason (`MagicMove/MagicMove/Plugin/Core/Plugin.m` on the `magicmove-next` branch). Host versions were not recorded.
