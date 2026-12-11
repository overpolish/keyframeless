# Time

## Render time is the input's own clock

In Final Cut Pro, `renderTime`, `startTimeForEffect:` and `startTimeOfInputToFilter:` are in the input's media time, where the clip sits in its source, not timeline time. `inPointTimeOfTimelineForEffect:` returns the project's own `0..duration` range rather than its origin, despite the name.

`timelineTime:fromInputTime:` is the only call that answers in timeline time, and it includes the project's start timecode. FCPXML's `<sequence tcStart="...">` is that same start timecode (`7200s` is `02:00:00:00`), so timeline time equals `tcStart` plus the project-relative seconds. Do not hard-code an offset: a fixed 3600 matched one project by coincidence.

Verified: measured in Final Cut Pro while building Sonar and Mirage's audio input. See "The clock" in `Legacy/Keyframeless X/README.md`.

## Rendering is out of order

Final Cut Pro renders frames out of order when scrubbing, for motion blur and for background renders, so a frame must be computable from its own time alone. Anything that accumulates across frames, such as a running filter, makes a frame depend on how the host reached it.

Verified: Mirage's audio smoothing, recorded in `Legacy/Keyframeless X/README.md`.
