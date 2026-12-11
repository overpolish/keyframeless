# ControlGeometry

Geometry for on-screen controls that does not depend on the host, in plain C: no FxPlug, no AppKit, no Metal. It is the arithmetic that is easy to get subtly wrong and the same for every plugin.

- `ControlNormalizedFromCanvas` maps a canvas point to normalized device coordinates for a pass into the control's texture. The texture's first row is the canvas's bottom, so canvas y = 0 is normalized y = +1 ([coordinates](../docs/host/on-screen-controls.md)).
- `ControlCoveringQuad` gives the two triangles that cover a shape's corners plus a reach, the area a distance-field shader needs for a line and its anti-aliasing, turned shapes included.
- `ControlRectWithScreenMargin` grows a rect in a layer's frame pixels by a margin measured on screen, from where three of its corners land on the canvas, so the margin looks the same at any zoom, layer scale or turn.
- `ControlCapsuleDistance` measures from a point to a disc or a pill lying along any axis, which hit-tests handles on a turned layer.
- `ControlCompassPoint` names the nearest of eight directions for a vector, which picks a handle's resize cursor from where it points on screen.

Canvas space is the drawing surface's pixels with y up; frame space is the layer's own pixels with its origin at the bottom-left corner.

## Tests

```sh
ControlGeometry/Tests/run.sh
```

Checks the canvas mapping's orientation, that the covering quad reaches past every corner of a turned shape, that the margin scales with the canvas and stays even on a layer squashed and turned, that degenerate rects are left alone, capsule distances across and along a pill, and the eight compass points. No host or GPU needed.
