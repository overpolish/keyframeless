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

Final Cut Pro exports a plugin title's parameters as `<param>` elements on its `<title>`, keyed by a path that ends in the plugin's own parameter ID: `key="9999/103028/103069/2/1/4"` was Text's Size (ID 4) as a generator, and `key="9999/103028/103029/3/103006/4"` is Size now that Text is a filter on the title's Title Background (registration.md). The middle numbers are object IDs inside the Motion template, so they are fixed by the template, not by FCP. Only parameters that differ from their defaults are written.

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

## Keyframes on a title's plugin parameters

Final Cut Pro stretches a Motion title's timeline over the clip, and keyframes on the plugin's parameters stretch with it. FCPXML writes those keyframes at seconds from the clip's start, not on the title's `start`-based media time other elements use, and FCP scales them by the clip's length over the template's (Text's title runs 150 frames at 29.97 fps, 5.005 seconds).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-12), from Text's log reading a hidden float parameter keyframed by FCPXML on titles with `start="3600s"`. Keyframes written at 0, 0.5 and 1.5 seconds were listed by `FxKeyframeAPI_v3` at 3600 + 0, 0.599 and 1.798 on a 6-second clip (6 / 5.005 = 1.199), at 3600 + 0, 0.500 and 1.499 on a 5-second clip, and at 3600 + 0, 1.199 and 3.596 on a 12-second clip. Written at 3600.5 and on, as `start`-based times, they landed an hour later. Reading the parameter with `getFloatValue:fromParameter:atTime:` at render time 3600 + r returned the value written for r divided by the same stretch: 0.834 at 0.5 seconds on the 6-second clip, where the keyframes 0 at 0 and 1 at 0.5 give 0.834 at 0.417. The keyframe API was also missing in some calls.

FCPXML also rejects a time that is not on a whole frame of the project ("The item is not on an edit frame boundary"), so every offset, duration and keyframe time is rounded to the frame rate.

Reading past the clip's end returns the value at its end, so a plugin cannot undo the stretch by reading later: on a 6-second clip, words written after 5.005 seconds were never reached. Text reads the Word parameter at the frame's own time, as keyframes set in FCP's inspector expect, and `scripts/word-timing-fcpxml.py` writes a word said t seconds in at t × template length / clip length, inside the template's timeline (`Text/Text/Plugin/Core/TextState.m`). Steno's caption titles used the same clip-relative times on parameters their Motion templates published.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-12). `scripts/word-timing-hold.fcpxml`, with times scaled this way, held the first word on a 6-second Highlight title until 4.3 seconds and then stepped through the rest, reaching the last word at 5.2 seconds.

Said Word was an integer slider, and the word between two keyframes depended on how FCP fills in an integer between them; read rounded down by `getIntValue:`, each word held until the next keyframe. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-12); with Said Word keyframed to 1 and then 3, each word held until the next keyframe rather than moving on halfway. It is now a custom parameter whose value class interpolates by holding the earlier word (`Text/Text/Plugin/Core/TextSaidWordValue.m`).

## Custom parameters in FCPXML

FCP exports a keyframed custom parameter as an ordinary `<param>` keyed by its ID, whose `value` is base64 of a Motion channel document: `<ozml version="5.15">` with a `Channel` factory, then `<parameter name=… id=… flags="12884901904">` holding `<numberOfKeypoints>`, a `<keypoint>` per keyframe with `<time>value timescale 1 0</time>` and `<value>`, and `<defaultVal>` and `<dataValue>`. Keypoint times are media times from the title's `start`, so 3601.5 is 1.5 seconds into a title starting at 3600. Each value is Motion's own base64, alphabet `*-0-9A-Za-z` with six bits a character, of an 8-byte big-endian length, a `*` byte, and an `NSKeyedArchiver` binary property list padded to whole 3-byte groups. That archive holds `BlindDataObject`, the plug-in's own `NSKeyedArchiver` archive of its value under the key `Custom Data`, and `DataIsLegacy` false. Python's `plistlib` writes both archives in a form the host and `NSKeyedUnarchiver` accept, the outer one byte for byte as FCP does (`scripts/word-timing-fcpxml.py`).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-14). A Text title with a test custom parameter keyframed to 0, 1 and 2 exported without crashing, in this form. A copy with keypoints rewritten by `plistlib` to 3, 1 and 2 at 0.5, 2.0 and 3.5 seconds imported into a new library, and FCP's own keyframe arrows stepped through the three, each showing its word. Unverified: whether FCP stretches these keypoint times with the clip as it does a number parameter's FCPXML keyframes; `scripts/word-timing-fcpxml.py` scales them as it scaled those.
## Dimming a parameter from the inspector

A parameter's flags change through `FxParameterSettingAPI_v5`'s `setParameterFlags:toParameter:`, and `kFxParameterFlag_DISABLED` dims the control. Text dimmed its Said Word slider this way while the clip's look ignored it, from the Text row's inspector refresh, which runs inside a custom parameter action; Said Word is now hidden and its own row dims itself.

From the SDK: `FxParameterAPI.h` documents the call and the flag, without saying whether a host accepts it from a custom view's refresh or whether it records an undo step. Unverified: that FCP dims a control this way as the clip changes, and that doing so adds nothing to Edit > Undo.

## Keyframes for controls the inspector does not show

Video Animation lists a plug-in's parameters that Final Cut Pro shows in the inspector and that can be animated, by name, and only those. A parameter hidden any way is gone from both: with `kFxParameterFlag_HIDDEN` at registration or through `setParameterFlags:toParameter:` at run time, with its channel's inspector bit set in the Motion template, or inside a group whose channel has that bit. A collapsed group keeps its parameters' keyframes, but Video Animation shows the group as one entry; publishing a grouped parameter by itself as well (`./<group>/<id>`, as FCP's own 360° Patch does) makes a second row for it outside the group. Parameters added at run time through `FxDynamicParameterAPI_v3` are never shown, as the template publishes the set when the title is applied (registration.md).

Hiding a parameter keeps its keyframes, and showing it again brings back its row, its entry and its keyframes. `FxDynamicParameterAPI_v3`'s `setParameter:name:` renames a parameter at run time; Video Animation shows the new name, and a custom view's row is unchanged. An animatable custom parameter registered and published with no name, so that its view draws its own label, is a blank entry until it is named this way, as Said Word is from its row's first refresh.

Final Cut Pro keeps three bits in a channel's flags for this, from reading `OZFxPlugParameterHandler` and the code that tests each bit: `0x400000`, tested by the inspector's views (`OZViewController`, `FFBlindDataCustomUIChannelController`) and FCPXML export, `0x10000`, tested by the curve editor and the keyframeable channels of FCP's masks, and `0x20`, tested by the timeline's keyframe rows. `kFxParameterFlag_HIDDEN` sets all three, and `setParameterFlags:toParameter:` only touches the bits in `0x41003C`, so FxPlug cannot set one alone; a template can, as FCP keeps a channel's flags saved in it (a visible plug-in parameter is `0x301000010`, a visible group `0x300001010`). With only `0x400000` set, Video Animation drops the parameter too, so it goes by the inspector's visibility. `+[FFEffect effectsToHideParamtersInMainInspector]` names five of Apple's FxPlug effects whose parameters FCP treats otherwise; no API reaches it.

So Text keyframes the Style panel's controls in slots (`Core/TextStyleSlots.h`, on PoseLanes' `KFSlots.h`): 128 custom parameters, registered hidden and published from the manifest's `publishHidden`, each shown with a view zero points tall once a control claims it. Each keyframe holds a pose (`PoseLanes/Sources/PoseLanes/include/KFPose.h`): a keypose, with its values and the transition into it, or the start of that transition. Text samples them itself through MotionTiming, as Final Cut Pro leaves a custom parameter's interpolation to the plug-in and offers only Delete Keyframe for its keyframes in Video Animation (keyframes.md). Claiming names the slot, shows it, sets its value and adds the first keyframe with `FxKeyframeAPI_v3`'s `addKeyframe:toParameter:andChannel:`, from a host action on the main thread, without stalling the host. Later values set at a time on a slot with keyframes are keyed there. The inspector cannot list keyframes without risking a stall (Said Word below), so the renderer, which lists them, records each slot's keyframes with their poses, from which the Style panel shows the playhead on a keypose, its arrows find the next one, its diamond deletes one with `removeKeyframeAtIndex:fromParameter:andChannel:`, the Style row follows keyframes moved or deleted in Video Animation once the mouse is up, and frees a slot it finds emptied (time.md for the clock, the half-frame tolerance and the delay before a new keyframe counts).

A parameter ID must not change kind between builds. Final Cut Pro rebuilds a title's channels from the saved document, so a title saved when an ID was a native colour, a folder of channels, still has that channel after the plug-in registers a custom parameter there. Asking for that parameter's keyframe count then crashes Final Cut Pro: `-[OZFxPlugParameterHandler runReadActionBlock:forParameterID:channelIndex:error:]` sees the channel's folder flag, casts it to `OZChannelFolder` without checking the result, and calls `getNumberOfVisibleDescendants` on null. A released plug-in must give a parameter of a new kind a new ID and leave the old one retired (`TextParameters.h`); Text is unreleased, so its Style slots took back IDs 31 to 158 from an earlier native layout, and a title saved with that layout must be deleted rather than opened. Verified: FCP 13.0 on macOS 27.2.1 (2026-12-20), a crash on launch reopening a project whose title claimed slot 31 as a native colour, rendered by a build with custom slots from 31; the block read from Ozone.

A slot's flags are set outright to its registration's, hidden or not, rather than read and changed: inside the host action of a click that keys a slot, `getParameterFlags:fromParameter:` read every slot's flags as 0, so a change worked out from them never showed the slot, while an inspector refresh read the same slot's as `0x20202`.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-16 to 2026-12-19), each by the maintainer with test parameters: hiding by flag, template bit and hidden group; the collapsed and the duplicated group; hiding and showing a keyframed slider; renaming Style Keys and Said Word; two slots claimed from a button, each with its own named entry, nothing in the inspector with a zero-height view, and freed once its keyframes were deleted in Video Animation. Verified with the Style panel's keyframe controls (2026-12-19): Outline Color keyed from the diamond with its own entry in Video Animation, the diamond amber on each keyframe and deleting it, and the arrows landing on the control's keyframes; the flags read as 0 from Text's log. Unverified: that 128 slots leave a title quick to apply and its inspector quick to open, that FCPXML export copes with them, and that a slot's name and visibility return as a project opens, which the Style row's first refresh gives again.
