# Keyframe speed

How Final Cut Pro moves a value between keyframes, what it offers a plug-in's parameters, and how it shows a keyframe's interpolation. A plug-in cannot set a title's interpolation in Final Cut Pro, so Text's Style slots, kept by PoseLanes (`PoseLanes/Sources/PoseLanes/include/KFSlots.h`), are custom parameters whose keyframes carry their own timing, sampled through MotionTiming. The sections on Final Cut Pro's menus, glyphs and curves describe the host.

## Only a native parameter's keyframes offer interpolation

Right-clicking a keyframe of a plug-in's custom parameter in Video Animation offers only Delete Keyframe, drawn as a square: the host moves a custom value between keyframes only through the value's `interpolateBetween:withWeight:`, so how it eases is the plug-in's to work out and to store. A native parameter's keyframes, such as an RGBA colour's, are diamonds and offer Final Cut Pro's interpolation menu (Linear, Ease In, Ease Out and the rest), even with `kFxParameterFlag_CUSTOM_UI` and a zero-height custom row, which keeps the parameter out of sight in the inspector.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-19), a Text title's Outline Color slot, a custom parameter, beside a published RGBA colour parameter with a zero-height custom row, each keyframed twice through the API. Unverified: what Final Cut Pro 11 and 12 offer for the native one.

## The Speed menu and the numbers it stores

Final Cut Pro 13's keyframe Speed menu (ProOSC, `-[POMotionPathBase menuSetKeyframeSpeed:]`) has Linear, Ease In, Ease Out, Ease Both, Hold and, for a motion path, From Path. Each item's tag is the keyframe interpolation it sets, which `OZInterpolatorStrategies::getInterpolator` maps to a class in ProChannel:

| Item | Tag | Interpolator |
| --- | --- | --- |
| Linear | 1 | `OZLinearInterpolator` |
| Ease In | 16 | `OZEaseInInterpolator` |
| Ease Out | 17 | `OZEaseOutInterpolator` |
| Ease Both | 15 | `OZEaseInterpolator` |
| Hold | 0 | `OZConstantInterpolator` |
| From Path | 200 | the motion path's own speed |

The undo step is named Set Speed. `OZChannelPosition3D::setSegmentSpeedAt` applies the choice to the keyframe at the playhead or else the one before it, and a keyframe's interpolation shapes the segment from it to the next. The same table has Bezier (2 to 5 and 9 to 12), Catmull-Rom (6), sine eases (7 and 8), exponential and logarithmic (13 and 14), and convex, concave and S-curve (19 to 21), which the Speed menu does not offer.

Verified: read from the ProOSC and ProChannel frameworks of FCP 13.0 on macOS 27.2.1 (2026-12-19). Unverified: the menu's behaviour in the viewer itself, against a keyframed Position.

## FxPlug's segment styles and Final Cut Pro's interpolations

`FxKeyframe.segmentStyle` reaches a keyframe's interpolation through two conversions in ProAppsFxSupport: `+[PAETileableXPCPlugIn segmentStyleToKeyframeStyle:]` and `keyframeStyleToSegmentStyle:` between the segment style and an internal bit-flag style, and `-[FxPlugAPIHandler(KeyframeHandler) curveInterpolationFromFxKeyframeStyle:]` and `FxKeyframeStyleFromCurveInterpolation:` between that and the interpolation number. `setKeyframeIndex:withKeyframe:forParameter:andChannel:` sets the interpolation and the tangents (`setKeyframeInfo:toChannel:atTime:`).

| Viewer Speed menu | Interpolation | Segment style |
| --- | --- | --- |
| Linear | 1 | `Linear` (1) |
| Ease In | 16 | `EaseOutCurrent` (5) |
| Ease Out | 17 | `EaseInNext` (4) |
| Ease Both | 15 | `EaseOutCurrentEaseInNext` (6) |
| Hold | 0 | `Constant` (0) |

`Continuous` (3) is Catmull-Rom (6), `Exponential` (7) and `Logarithmic` (8) are 13 and 14, and `Bezier` (2) sets interpolation 4; interpolation 2, Bezier, reads back as `Constant`.

Verified: read from ProAppsFxSupport of FCP 13.0 on macOS 27.2.1 (2026-12-19), and Ease In and Linear chosen in Video Animation read back as `EaseOutCurrent` and `Linear` (Text's log, 2026-12-19). Unverified: that a style set through the API shows in Video Animation's menu and glyphs as the same choice made there.

## Video Animation's keyframe menu and glyphs

Video Animation's keyframe menu (`-[FFCurveEditorLayer keyframeContextMenu]`) tags its items with interpolation numbers, Linear 1, Ease In 16, Ease Out 17, Ease Both 15 and Hold 0, and marks them from the keyframe's two speeds, `keyframeLeftSpeed:` for how the value arrives and `keyframeRightSpeed:` for how it leaves: checked when both sides show the choice, a dash beside each side's when they differ. The speeds come from ProChannel's `OZChannel::getKeypointLeftSpeedAt` and `getKeypointRightSpeedAt`, which pass the previous keyframe's interpolation, the keyframe's own, whether there is a previous one, and the curve's `shouldEaseInOnFirstKeypoint` flag to `OZComputeKeyframeLeftSpeed` and `OZComputeKeyframeRightSpeed`:

- Left: after a slow end (15 or 17) Ease In, or Ease Both (15) when the keyframe's own move also starts slowly (15 or 16); after a slow start only (16) Linear; otherwise the previous interpolation, Hold for a hold. A first keyframe is Hold if it holds and otherwise Linear, unless the curve's flag is on, which makes it Ease In, or Ease Both before a slow start.
- Right: a slow start (15 or 16) is Ease Out, or Ease Both after a slow end; a slow end only (17) is Linear; otherwise the keyframe's own interpolation.

The glyph is `+[FFCurveEditorKeyframeAssets keyframeAssetIndexWithLeftKeyframeSpeed:andRightKeyframeSpeed:]`, a 10 by 10 table over the two speeds (Linear, Ease In, Ease Out, Ease Both, Hold, Bezier, Catmull-Rom, exponential, logarithmic, From Path) into Flexo's `F_Timeline_EffectKeyframes_*` images: Linear, EaseIn, EaseOut, EaseBoth, Hold, EaseInHold, HoldEaseOut, LinearInHold, HoldLinearOut and From Path. Each draws a side as a half: a point for linear, round for an ease, square for a hold, with a fine dark line between halves that differ; a round or square half is 5 points to the diamond's 4.625.

Choosing an item calls `OZChannel::setKeypointSpeedAt`, which sets the keyframe's interpolation and the previous keyframe's (`setCurveSegmentSpeedsFromKeyframeSpeed`):

| Choice | Previous keyframe | The keyframe |
| --- | --- | --- |
| Linear | 15 and 16 become 16, a hold stays, otherwise 1 | 15 and 17 become 17, otherwise 1 |
| Ease In | 15 and 16 become 15, otherwise 17, a hold included | 6, 15 and 17 become 17; a hold, 13 and 14 stay; otherwise 1 |
| Ease Out | 6, 15 and 16 become 16; a hold, 13 and 14 stay; otherwise 1 | 15 and 17 become 15, otherwise 16 |
| Ease Both | 15 and 16 become 15, a hold stays, otherwise 17 | 15 and 17 become 15, otherwise 16 |
| Hold | unchanged | 0 |

On a first keyframe, the previous keyframe's part sets the curve's flag instead: on for Ease In and Ease Both, off otherwise. FxPlug's keyframe API carries interpolations as segment styles and has nothing for that flag, so a plug-in can neither see nor set an eased first arrival on a native parameter, and reads a first keyframe set to Ease In and Hold in Video Animation as a plain hold.

This naming differs from the viewer's Speed menu, where the same tags apply to a motion path's speed.

Verified: read from Flexo and ProChannel of FCP 13.0 on macOS 27.2.1 (2026-12-19). Verified: FCP 13.0 on macOS 27.2.1 (2026-12-19), by the maintainer and from Text's log, a Style slot's keyframes: a first keyframe with `EaseOutCurrent` (16) drawn linear in and round out with dashes beside Linear and Ease Out, the hold after it linear in and square out, two holds squares, and a first keyframe set to Ease In and Hold drawn round in and square out while FxPlug listed it as `Constant`.

## Where Final Cut Pro sets interpolation

Only Video Animation sets the interpolation of an effect's or title's parameter: right-clicking a keyframe (`-[FFCurveEditorLayer keyframeContextMenu]`, `menuSetKeyframeSpeed:`) or the curve between two keyframes (`segmentContextMenu`, `menuSetSegmentSpeed:`). The viewer's keyframe menu (ProOSC's `-[POMotionPathBase menuSetKeyframeSpeed:]` and `menuSetInterpolation:`) works only on Position's motion path, and the mask and shape menu (`-[OZRotoshapeOnscreenControl menuSetInterpolation:]`) on a shape's points. The inspector's keyframe button adds and deletes keyframes; ProInspector's only interpolation setter is a gradient's. Motion's curve editor ships in ProCurveEditor and is referenced from Ozone, but not from Flexo, FCP's own interface code.

Verified: callers read from Flexo, ProOSC, ProInspector, Ozone and ProCurveEditor of FCP 13.0 on macOS 27.2.1 (2026-12-19). Unverified: that nothing in FCP opens Motion's curve editor.

## A plug-in cannot set a title's keyframe interpolation

`setKeyframeIndex:withKeyframe:forParameter:andChannel:` becomes a keyframe transaction FCP applies at once (`-[PAETileableXPCPlugIn setKeyframeForTransaction:]`, `copyV3Keyframe:toV2KeyframeInfo:withV2Time:`, which maps the segment style correctly). The setter (`-[FxPlugAPIHandler(KeyframeHandler) setKeyframe:withInfo:forParam:andChannel:]`) mixes two clocks: it takes the keyframe's time from `keyframeAtIndex:fromChannel:`, the curve's local time, and compares it with the plug-in's time converted by `fxTimeToFigTime:withConversionData:`; when they differ it asks `OZChannel::hasKeypointAt`, which takes global time, and fails with `kFxError_InvalidTime` (4) if a keyframe is there, or else moves the keyframe; it then calls `setKeyframeInfo:toChannel:atTime:`, which turns the time from global to local before `OZChannel::getKeyframe` and logs "Invalid vertex" when nothing is there. `addKeyframe:toParameter:andChannel:` does the same with the time it converts itself: it adds the keyframe, then fails to find it to set its style. So where a parameter's local and global times differ, as for a Text title's, no time a plug-in passes sets the interpolation: the equal path cannot find the keyframe, and the unequal path fails or would move it. FCP only logs these failures ("Unable to set keyframe due to error ... Code=4"); the plug-in's call returns no error.

Text therefore keeps its Style slots custom, so Final Cut Pro's interpolation never applies to them. Each keyframe holds a keypose (`PoseLanes/Sources/PoseLanes/include/KFPose.h`) carrying its values and the transition into it, a duration and an easing, and the renderer moves into each keypose through MotionTiming.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-19), FCP's log for a Style slot set from the Style panel, written directly and by moving it aside and back: "Invalid vertex in setKeyframeInfo:toChannel:atTime:" and code 4 for every channel, the renderer listing the old styles and times afterwards; and "Invalid vertex" when the slot's first keyframe was added. The paths read from ProAppsFxSupport, Ozone and ProChannel. Unverified: whether a parameter whose local and global times match, such as an effect's rather than a title's, can be set.

## A plug-in's keyframe edits undo one at a time

Inside a host action, a plug-in's undo group and its value writes travel together and land as one undo step named for the group: FxPlug's `-[FxRemoteParameterHandler startUndoGroup:]` opens a live scope, `setCustomParameterValue:toParameter:atTime:` checks `isThreadLive`, and `endUndoGroup` sends `hostSession:handleUndoTransaction:reply:`, which Ozone's `-[OZFxPlugParameterHandler startUndoGroup:]` and `endUndoGroup` turn into `maybeBeginChannel:changes:actionName:forObject:` and `maybeEndChannel:changes:forObject:` on the clip's change controller. `-[FxRemoteKeyframeHandler removeKeyframeAtIndex:fromParameter:andChannel:]` goes out at once as a keyframe transaction (`handleKeyframeTransasction:error:`), which the host applies through `runWriteActionBlock:forParameterID:channelIndex:error:`, outside the group, as an undo step of its own named Parameter Changed. FxPlug offers no way to put a keyframe edit in the group. So an action that removes keyframes undoes in several steps: each removal, then the values written. Adding a keyframe by setting a value at a time on a keyframed custom parameter is a value write, part of the group.

An undo reverses one step at a time, so a plug-in that changes keyframes in answer to what it sees would see each half-undone state as an edit and write over it, taking the next undo's place. PoseLanes keeps one keyframe per keypose, with each transition's length stored in it rather than marked by a keyframe of its own, and writes keyframes only when asked, so each of its edits is one keyframe write and undo is never fought.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-20), by the maintainer: deleting a Style slot's first keypose, which removes it and its start, took two or three undos, the first named Undo Parameter Changed, and the lane deleted the start again as the undo restored it. FxPlug read from the FxPlug framework and Ozone of FCP 13.0. Unverified: the order the host applies removals and an action's value writes in when one action has both.

So a title's keyframe cannot be moved in one step. PoseLanes moves a keypose (`KFSlotMoveKeypose`) by writing its pose at the new time, which adds a keyframe there inside the action's undo group, and then removing the old one, which lands as an undo step of its own: two undos put it back. It adds before it removes, so a lane with one keypose never stands without keyframes.

Unverified: a move from Text's timing strip in FCP 13.0, and that two undos restore it.

## The ease curves

The three eases are one function, `PCMath::easeInOut` in ProCore, with different fractions of the segment's time `u`: the value speeds up evenly over the first `a`, moves steadily, and slows evenly over the last `b`. With `s = a + b`, both scaled down so `s` is at most 1:

- for `u < a`: `u² / ((2 − s) a)`
- for `a ≤ u ≤ 1 − b`: `(2u − a) / (2 − s)`
- for `u > 1 − b`: `1 − (1 − u)² / ((2 − s) b)`

Ease In is `a = 0.5, b = 0`, so it starts slowly; Ease Out is `a = 0, b = 0.5`, ending slowly; Ease Both is `a = b = 0.25`. `OZLinearInterpolator::easeTimeWithFactors` multiplies both by 2 less the keyframe's bias (`OZStaticVertex::getBias`), which a new keyframe sets to 1, so they stand as given unless a bias was changed in Motion's curve editor.

Verified: read from ProChannel and ProCore of FCP 13.0 on macOS 27.2.1 (2026-12-19). Unverified: sampled values of an eased native parameter compared with the formula.

## Adding and deleting keyframes keeps the eases

Final Cut Pro adjusts speeds as keyframes come and go, so a move keeps how it starts and ends (ProChannel, with the motion-path flags off):

- A keyframe added inside a segment splits its speed (`OZComputeSplitSegmentSpeedsPreservingInOutEase`): Ease Both becomes Ease In then Ease Out, Ease In becomes Ease In then Linear, Ease Out becomes Linear then Ease Out, and Linear and Hold stay on both sides.
- A keyframe added after the last (`OZSegmentSpeedsForKeypointInsertedAfterLastKeypoint`) leaves the old last keyframe Ease In if it had a slow start (Ease In or Ease Both), Hold if it held, and Linear otherwise; the new one is Hold after a Hold and otherwise Linear.
- A keyframe added before the first (`OZSegmentSpeedsForKeypointInsertedBeforeFirstKeypoint`) is Hold before a Hold and otherwise Linear.
- Deleting a keyframe (`OZComputeMergedSegmentSpeedPreservingInOutEase`) gives the keyframe before it a speed that keeps its own slow start and, when a keyframe follows, the deleted one's slow end: Ease In with a slow end becomes Ease Both, Linear with one becomes Ease Out.

Verified: read from ProChannel of FCP 13.0 on macOS 27.2.1 (2026-12-19). Unverified: what the motion-path flags change, which Text's controls do not use.
