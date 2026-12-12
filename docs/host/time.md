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
