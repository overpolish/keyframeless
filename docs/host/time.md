# Time

## Render time is the input's own clock

In Final Cut Pro, `renderTime`, `startTimeForEffect:` and `startTimeOfInputToFilter:` are in the input's media time, where the clip sits in its source, not timeline time. `inPointTimeOfTimelineForEffect:` returns the project's own `0..duration` range rather than its origin, despite the name.

`timelineTime:fromInputTime:` is the only call that answers in timeline time, and it includes the project's start timecode. FCPXML's `<sequence tcStart="...">` is that same start timecode (`7200s` is `02:00:00:00`), so timeline time equals `tcStart` plus the project-relative seconds. Do not hard-code an offset: a fixed 3600 matched one project by coincidence.

Verified: measured in Final Cut Pro while building Sonar and Mirage's audio input. See "The clock" in `Legacy/Keyframeless X/README.md`.

## Rendering is out of order

Final Cut Pro renders frames out of order when scrubbing, for motion blur and for background renders, so a frame must be computable from its own time alone. Anything that accumulates across frames, such as a running filter, makes a frame depend on how the host reached it.

Verified: Mirage's audio smoothing, recorded in `Legacy/Keyframeless X/README.md`.

## A clip's last frame

Final Cut Pro's last frame of a clip sits one frame before its out point, so a motion timed to end at the clip's duration never reaches its final pose: the frame before it is the last one shown, and the motion looks cut short. Text takes a clip to end one frame early (`TextTimingInClip` in `Text/Text/Plugin/Core/TextState.m`), with the frame from `FxTimingAPI_v4`'s `frameDuration:`, which for a title is the project's.

Verified: Keyframeless snapped every lane's final keypose to `(clip duration - frame duration) / clip duration` for this reason (`Legacy/KeyframelessKit/KeyframelessKit/Math/Timing/KKTimelineAIMerge.h`), and Text's out motions were seen cut short in FCP 13.0 on macOS 27.2.1 (2026-12-12) before the same rule.

## Moving the playhead

`FxCommandAPI_v2`'s `movePlayheadToTime:error:` moves Final Cut Pro's playhead to a time on the timeline clock, the one `timelineTime:fromInputTime:` answers in. Keyframe times from `FxKeyframeAPI_v3` and the time a custom parameter action reports are on the clip's media clock, like render times, so a plug-in converts a keyframe's time with `timelineTime:fromInputTime:` before seeking to it; passed as it is, the seek lands at the clip's end. Its result is no guide: it reports NO for moves it makes.

`performCommand:error:` is the only other way. `kFxCommand_PreviousKeyframe` and `kFxCommand_NextKeyframe` report NO from a plug-in's floating panel and leave the playhead where it is. `kFxCommand_PreviousFrame` and `kFxCommand_NextFrame` report NO too, but move the playhead a frame each, though a run of them sent in one host action can drop one.

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-19), from Text's log as the Style panel's keyframe arrows were built, with a title starting at 3600 seconds: a seek to 3602.11 in media time landed at 3607.97, the clip's end; the keyframe commands never moved the playhead; 69 previous-frame commands in one action moved it 68 frames. Mirage's timeline scrubbed with `movePlayheadToTime:` and found its NO untrustworthy on connected clips (`Legacy/KeyframelessKit/KeyframelessKit/Plugin/CustomViews/KKPlugin+InspectorCallbacks.m`). Verified after converting: the arrows land on their keyframes (2026-12-19, by the maintainer).

## A title's keyframes sit on the template's frames

Final Cut Pro stretches a Motion title's timeline over the clip (parameters.md), and keyframes on the plug-in's parameters sit on the template's own frames, stretched with it, not on the clip's. A keyframe added at the playhead, on one of the clip's frames, is listed a little off it: added at 3603.100 seconds on a 60 fps clip, it was listed at 3603.096. So a plug-in takes the playhead to be on a keyframe within half of the clip's frame (`frameDuration:`), and moves the playhead to the clip's frame nearest a keyframe rather than to the keyframe's own time. Mirage judged a keypose present within half a frame for the same reason (`Legacy/KeyframelessKit/KeyframelessKit/Math/Timing/KKTimingEvaluation.m`).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-19), from Text's log; with a 1-millisecond tolerance the Style panel's keyframe diamond never showed the playhead on a keyframe, and with half a frame it does.

## A keyframe added through the API arrives a moment later

`FxKeyframeAPI_v3`'s `addKeyframe:toParameter:andChannel:` returns before the keyframe is there: a render that counts the parameter's keyframes just after can find none. PoseLanes treats a slot as emptied only on a count begun more than a second after it last wrote the slot, and ignores counts begun sooner (`PoseLanes/Sources/PoseLanes/KFSlotRecord.m`).

Verified: FCP 13.0 on macOS 27.2.1 (2026-12-19), from Text's log, where a slot found empty just after its claim was freed with its two keyframes before the guard.
