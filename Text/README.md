# Text

An FxPlug generator that draws its own text, so titles and captions do not depend on Motion's text layers or on how a Motion title template is built. It appears in Motion under Library > Generators > Keyframeless as Text · KF, and in Final Cut Pro's Titles browser under Keyframeless as Text, through the Motion template in `Template/`.

## Parameters and controls

The inspector stays small: a template, the text, the font, and whether the template's motion plays.

- A header with the monochrome Keyframeless mark heads the inspector.
- **Template**: a gallery of the templates, bundled ones first, in a grid two and a half rows tall that scrolls down and fades at the edge with more beyond it, its tiles widening to fill each row, each a sample word set in the template's style by the render's own masks with the template's name beneath. A search on the same line as Creator… narrows the grid to templates whose name or summary hold every word typed, ignoring case and accents; when none match, a magnifying glass and "No templates match" stand in the grid's place. Picking one restyles the clip in one undo step; the clip's template is ringed. **Creator…** opens the Creator.
- **Text**: the clip's text in a field three lines tall that scrolls past them. Line breaks start new lines, and lines wrap to Width. When the template has an accent, a right-click accents the word under it or the selection, or takes the accent back, and Clear Accents removes every one; accented words show in the accent's colour. Typing writes the text as you go, each change an undo step, the accents following the edit. The text is stored with its accents as inline markup in the hidden Text parameter: `The *quick* fox` accents "quick", and a backslash keeps the next character literal (`\*`, `\\`). FCPXML from Steno can set accents the same way.
- **Font**: two pop-ups, the family and then its face (Regular, Bold, Italic and so on), each item drawn in its own face. The face is stored by PostScript name in a hidden Font Name parameter, which FCPXML can set; the host's font menu is not used because it crashes FCPXML import and export in FCP 13.0. A face not installed on the Mac stays named, marked missing, and draws in the system font.
- **Animate In** and **Animate Out**: whether the template's motion plays as the clip starts and ends. On by default.

Everything else is hidden and set by a template, the Creator or the on-screen control. The numbers stay parameters, so they keyframe through the on-screen control and survive FCPXML export:

- **Size**: the type size in pixels of the full-resolution frame, like Motion's own text, so a reduced-resolution preview shows the same picture. 100 by default.
- **Alignment** and **Anchor**: left, centre or right, and which of the box's top, middle or bottom sits at Position. The lines line up on the chosen side, and Position holds that side and edge, so bottom-anchored captions keep their last line in place as lines are added above.
- **Line Spacing**: pixels of the full-resolution frame added between lines; negative tightens them. Templates give it in ems, scaled by the clip's Size when applied.
- **Tracking**: space after each character, as a percentage of the type size.
- **Width**: the text box's width in pixels of the full-resolution frame, which lines wrap to. 0 fits the box to the longest line and wraps only at the frame's width.
- **Color**: the fill, with alpha for opacity.
- **Position**: the box's anchor point, as a point parameter.
- **Look**: the rest of the style as JSON: capitals, the layer stack and motion (`Plugin/Look/TextLookJSON.h`). A clip keeps its look whole, so it renders the same wherever its template went. FCPXML imports it but, as with Text, does not export it.
- **Template**: the number of the template the clip came from, 0 for a style made in the Creator and not saved. It is a number so FCPXML export keeps it.

A new clip takes the first bundled template's style.

## Looks, templates and motion

A look's lengths are in ems of the type, so a look scales with Size. A look is a stack of layers drawn back to front, each a built-in function any template can add: the face in the clip's Color, an outline around it, a shadow or glow cast from the face and the stack's outline together, a background box behind the block or behind each line, as captions are set, or a mark on the word being said: a pill behind it, a line under it, or a glow around it. Their order is the template's, so an outline can sit behind the face, showing only its outer half, or in front of it. Shadows and glows are blurred on the CPU (three box blurs, close to a Gaussian), and every tile paints a margin of its blur so tiles join without seams. Shader layers will join the same stack.

A look can set marked words apart in an accent: their own face, a multiple of the type size, and their own colour or the clip's. A coloured accent paints its words as a mask of their own. It can also arrange the lines: wrapped as written; stacked a couple of words to a line, each accented run on a line of its own; or as a staircase, each line starting a step further along, the box growing to hold the steps while its anchor stays at Position.

A look can follow the words as they are said. Until Steno supplies word timings, the words are said one after another at an even pace over the clip, up to where its out motion starts. Each word can come on as it is said, playing the word in motion from that moment; with a number of words showing, each goes off with the word out motion as the word that many after it is said; the said word can take a colour of its own; and pill, underline and word glow layers mark it. A pill and an underline slide and stretch from the word before over 150 ms, eased out, while the two share a line, and move at once to a word on another line; a word on a pill takes black or white, whichever reads on it, unless the look gives the said word a colour; a word's glow comes up over 120 ms as the one on the word before dies away. Words come on as said only while Animate In is on, and a still picture, as the gallery shows, has every word showing and the first one said.

Motion is data too: tracks of keyframes over opacity, scale, offsets and rotation, eased, for the whole text and for each word. Rotation about the horizontal and vertical axes turns a piece as a card flips; a flat transform has no perspective, so the piece narrows by the turn's cosine. The in phase runs from the clip's start, each word a delay after the one before, since a title has no word timings; the out phase is timed to finish as the clip does. A frame's pose depends only on its time in the clip, so out-of-order renders agree.

A template is a manifest giving what it sets apart from the base style, with the extension `kftemplate`. The bundled ones are in `Text/Plugin/Resources/Templates`, adapted from Screenwide's: Box sets type on a dark rounded box, Shadow outlines it over a soft shadow, Rise sets heavy capitals that rise into place word by word, Clean outlines type with no box, Offset sets heavy capitals over their own shape a step below, Pop pops big capitals in where they sit, Editorial sets accented words in a serif italic, Supersize sets them far larger, Stack sets a word or two a line with accented words large on their own, Staircase steps its lines, Highlight sets the said word on a yellow pill, Karaoke lights it green, Glow lights it up, Underline slides a line under it, Punch pops condensed capitals in with the said word yellow, Stagger raises each word in as it is said with three showing at a time, and Flip turns each word round as it is said. Their fonts, Inter, Montserrat, DM Sans, Anton and Instrument Serif, ship in `Resources/Fonts` with their SIL Open Font Licences and are registered for the plug-in's process alone. Saved templates go to `~/Library/Application Support/Keyframeless/Text Templates`.

## Creator

The Creator opens in a window the host makes for the plug-in, its parts laid out again whenever the window is resized. It shows the clip's text in the style being made beside the controls, drawn by the render's own masks, and plays the motion on a loop with Play. The controls cover the type (font, colour, alignment, line spacing, tracking, capitals, arrangement and a staircase's step), the accent (switched on, its face, size and own colour), the words (coming on as said, how many show, and the said word's colour), the layer stack, front first, each layer under a heading that moves it forward or back or removes it, with Add Layer for another, and the in and out motion, picked from presets. **Apply to Clip** writes the style to the clip in one undo step; **Save as Template** adds it to the gallery under its name and applies it. Colours are hex fields, since the system colour panel may not open from a host's remote window.

In the viewer a box surrounds the text with a margin of 6 points on screen at any zoom, which keeps the glyphs inside it while the picture catches up with a zoom. Resting the pointer inside it turns the box's line Keyframeless orange and shows an open hand; dragging closes the hand and moves the text by writing Position. The box has a disc on each corner and a pill on its left and right sides, and the one under the pointer turns orange:

- Dragging a corner scales Size, Line Spacing, and Width when it is set, keeping the opposite corner still.
- Dragging a side sets Width, so the lines reflow, keeping the opposite side still. With Width at 0 the drag starts from the box's fitted width.
- Holding Option during either keeps the box's centre still instead.

A drag writes only the parameters it changes, each in its own undo step per pointer movement. The host redraws the control only on pointer events, so its states change at once rather than animating.

Double-clicking the text edits it on the picture. The handles hide, the pointer becomes an I-beam, and a white caret stands where the click landed. Typing writes Text as each key is pressed, so the render shows every keystroke, and each key is its own undo step. Return adds a line break, Delete and forward delete remove a character or the selection, and the arrows move the caret, extending the selection with Shift. A press in the text places the caret, a drag selects, a double-click selects a word and a triple-click a paragraph. A press anywhere else ends editing and does nothing more: the host passes a control only presses its hit test claims, so while editing the control claims them all. While editing, the control claims the keys it uses, so Space types rather than playing. The host passes a control no Escape, no ⌘ shortcuts and no accents from dead keys or input methods, so copy, paste and accented text stay in the inspector's Text field.

## Motion template

`Template/title.moti` is generated by `scripts/motion-template.py build Text` from `Template/template.json`, the shared skeleton `scripts/templates/title.moti.in`, and Text's own parameter registration, which `Tests/ParameterExport.m` exports. Every parameter that is not hidden is published, in the order `addParametersWithError:` registers it: the header, the Template row, Text, the Font row and the two motion switches. `scripts/motion-template.py install Text` installs it for your account. Do not publish a Text title by hand in Motion: a hand-published one has its own object IDs, so its FCPXML keys differ.

The generated title pins the plugin node's ID, so FCPXML reaches each parameter at a fixed key, `9999/103028/103006/2/1/<parameter ID>`, with the effect `uid` `~/Titles.localized/Keyframeless/Text/Text.moti` for a per-user install:

| Parameter | ID | `<param>` value |
| --- | --- | --- |
| Text | 1 | the string; never exported by FCP |
| Position | 2 | `x y`, fractions of the frame |
| Size | 4 | frame pixels |
| Color | 5 | `r g b a` |
| Width | 6 | frame pixels; 0 fits the text |
| Font Name | 7 | PostScript name; never exported by FCP |
| Alignment | 10 | 0 left, 1 centre, 2 right |
| Anchor | 11 | 0 top, 1 middle, 2 bottom |
| Line Spacing | 12 | frame pixels |
| Tracking | 13 | percentage of the type size |

## Layout

- `Text/Plugin/` is the XPC service PlugInKit registers. `Info.plist` declares the generator (`FxGenerator`) and its on-screen control (`FxOnScreenControl`) in the Keyframeless group.
  - `Core/TextPlugin.m` registers the parameters. `Core/TextState.m` reads them for one time, for the render and the on-screen control alike, and carries them to the render in the plugin state, because parameters cannot be read while rendering.
  - `Layout/TextStyle.m` holds the font, size, colour, line spacing and tracking, and finds the installed face for a stored font name.
  - `Inspector/TextFontRow.m` binds [InspectorControls](../InspectorControls/README.md)' font row to the hidden Font Name parameter through [PluginHost](../PluginHost/README.md): it refreshes on the inspector clock and writes a pick in one undo step. `Inspector/TextTemplateRow.m` is the gallery, built from InspectorControls' title bar, search field and card grid, with each card's picture drawn by `Render/TextPreview.m`. `Inspector/TextTextRow.m` is the Text row, InspectorControls' text area bound to the Text parameter's markup (`Look/TextMarkup.m`).
  - `Core/TextTemplateWrite.m` reads a clip's style as a template and writes a template's style to a clip, for the gallery and the Creator alike.
  - `Look/` holds the look (`TextLook`, a stack of `TextLayer`s) and its motion (`TextMotion`) with their JSON, the motion presets, templates and their library, and font registration. None of it needs the host.
  - `Layout/TextLayout.m` lays the text out once for a frame: its box in the frame's own pixels, placed by alignment and anchor, and its lines with their baselines, boxes and words. The render draws from it and the on-screen control takes its box from it, so the box always matches what is drawn; per-word motion and the marks on the said word build on the word boxes, each taking the punctuation beside its word.
  - `Render/TextScene.m` poses a layout at one moment: each word's transform and opacity from the motion, and the word being said (`Look/TextSpeech.m`), with words coming on as said or going off as later ones are. `Render/TextScene+Said.m` places the pill and underline on the said word, sliding from the word before. `Render/TextRaster.m` paints one mask of a scene for a region of the output and blurs masks. `Render/TextLayers.m` builds a region's masks, one per layer of the look, with their colours, which `Render/TextRenderer.m` draws on the GPU and `Render/TextPreview.m` composites on the CPU for the gallery and the Creator. Masks are one byte a pixel, bottom row first like FxPlug's textures, and every tile paints the same frame-wide scene, so tiles join without seams. [RenderSupport](../RenderSupport/README.md)'s `RSDrawMasks` fills them into the host's tile in their colours, in any pixel format.
  - `Creator/` is the Creator: its model, panel, view and window, its rows from InspectorControls.
  - `Render/TextShaders.metal` only includes RenderSupport's and OnScreenControls' shaders, so they compile into this plugin's default library.
  - `OSC/TextOSC.m` subclasses [OnScreenControls](../OnScreenControls/README.md)' `OSCControl`: it lists one box, the layout's box around the text, with corner and side handles, and writes the parameters a drag changes. Drawing, hit testing, hover, cursors, click counts and undo are the package's.
  - `OSC/TextOSC+Editing.m` edits the text on the picture: it opens on a double-click, places and extends the selection, applies keys and writes Text, and lists the caret and selection for the package to draw. `OSC/TextEditing.m` holds what each key does to the text and selection as plain functions, and `Layout/TextLayout+Editing.m` places carets and selections on the layout's lines and finds the insertion point under a press.
  - `OSC/TextDrag.m` works out the Size, Width and Position a drag of the body or a handle leads to, without the host.
- `Text/Wrapper Application/` holds the wrapper application's Info.plist and its one-line `main()`; everything else comes from the [WrapperApplication](../WrapperApplication/README.md) package.

Each folder is its own synchronized group in the Xcode project, bound to one target, so new files join the right target without exception lists. Host behaviour the code relies on is recorded in [docs/host](../docs/host/README.md).

## Tests

```sh
Text/Tests/run.sh
```

`ParameterExport.m` is not a test: `KF_TEST_SUITES=ParameterExport Text/Tests/run.sh <file>` writes the parameter registration as JSON for the template generator. The suites run with AddressSanitizer and UndefinedBehaviorSanitizer:

- `LayoutTests.m`: the box sits on Position by alignment and anchor with the lines lined up on that side; lines run down the box with their own baselines; words have their own boxes inside their line; line spacing and tracking add what they say; a set Width is the box's width with the lines wrapped inside it; fonts are found by any name; and the state survives the trip to the render.
- `RasterTests.m`: the text is centred and sized from the frame, the first line sits at the top, tiles drawn one by one match the frame drawn whole, a half-resolution frame shows the text at half the size, no layout clears the tile, and the box encloses every drawn pixel under every alignment and anchor, with spacing and tracking.
- `DragTests.m`: the body moves the text; a corner scales about the opposite corner under every alignment and anchor, and only along its diagonal; Option scales about the centre with Width and Line Spacing scaling too; sides set Width keeping the opposite side and the anchored edge; and every drag stays within the parameters' ranges.
- `EditingTests.m`: every insertion point has a caret that a press finds again; text ending in a line break has an empty last line a caret and a press reach; a wrapped line ends before its space; selections cover their share of each line, line breaks included; up and down keep the caret's x; with no text the caret stands at Position; and typing, Return, deletes over whole composed characters, arrows with and without Shift, and Escape do what a text field does, while other keys stay the host's.
- `LookTests.m`: hex colours; looks survive JSON whole with their layers in order and read leniently, one bad field or unknown layer never losing the rest; manifests give only what differs from the base; the six bundled templates load in order, each ending in its face, with fonts that resolve by name; saved templates reload and announce themselves; and the Creator's model gives back the template it started from, adds layers where they belong and moves them within the stack.
- `MotionTests.m`: easings, tracks holding their ends, words coming on in turn, the out phase finishing with the clip, phases turned off, poses combining, turns included, and every preset found again by name.
- `StyleTests.m`: the outline shows outside the face; masks follow the stack's order and colours, an outline in front of the face included; shadows fall at their angle; blurred layers drawn for two tiles match the frame drawn whole; boxes cover the block or each line; motion fades and moves the type and makes a scene cover its whole tile; a turned word narrows by the turn's cosine about its centre; and the preview composites the layers the right way up; accented words take their face, size and own colour mask; and a staircase steps its lines with the box keeping its anchor under every alignment.
- `MarkupTests.m`: accent markup reads with its escapes and unclosed asterisks, writes back the same, carries the accented words through edits made anywhere, toggles words on and off, and stacks words with accented runs on lines of their own.
- `SpeechTests.m`: words are said at an even pace up to the out motion, the last staying said; a pill sits padded behind the said word and slides from the word before, the word on it in contrasting ink; an underline sits under the word at its distance below the baseline; a said colour paints the word apart; a word glow hands over from word to word; revealed words come on as said, punctuation with them, and go off when only the latest show; a still shows every word; and the words settings round-trip through JSON.
- `FontRowTests.m` checks the Font row against a host double: it shows the stored value, writes a pick once in one host action and one named undo step, and goes back to the stored value when the host refuses the write.
- `TextRowTests.m` checks the Text row against a host double: it shows the stored text with accented words set apart, typing writes the text with its accents carried through in one undo step, and its menu accents and clears words, offering nothing when the template has no accent.

The control's drawing and pointer handling are tested in OnScreenControls; how they behave in the host is checked there.

## Checking it in Motion

Build the **Text** scheme, register the build with `pluginkit -a` (see the [root README](../README.md#build-and-test)), relaunch Motion, and add Text · KF from Library > Generators > Keyframeless.

1. "Text" reads upright in white in the middle of the canvas, with a square-cornered white box a few points outside it, discs on its corners and pills on its left and right sides.
2. Hovering inside the box turns it orange and shows an open hand; dragging moves the text and the box together, and Edit > Undo puts it back.
3. With Position keyframed, dragging at another time sets a keyframe there.
4. Editing the Text field, including a line break, resizes the box to the new text.
5. The Font row lines up with the rows around it. Picking a family keeps the weight and slant where the family has them; picking a face redraws the text and its box, and Edit > Undo goes back.
6. Dragging Size scales the text and box together, and Size keyframes.
7. Picking a colour changes the text's fill and matches a Motion rectangle given the same colour, including in a wide-gamut HDR project. Lowering the colour's opacity fades the text without darkening its edges, and Color keyframes.
8. Dragging a corner scales the text with the opposite corner still and a diagonal resize cursor; with Option it scales about the centre. Dragging a side pill reflows the lines and sets Width, with the opposite side still. Edit > Undo steps back through the drag, and on a rotated layer the cursors point along the turned box.
9. In the Creator, the Alignment buttons line up the lines on their side and move the box so that side sits at Position once applied; top, middle and bottom do the same for the box's edges. With the bottom anchored, adding a line grows the box upwards.
10. Zooming the canvas, lowering the render resolution, or moving and rotating the layer with Motion's own transform keeps the box on the text, and the text keeps its size relative to the frame.
11. Double-clicking the text hides the handles and shows a white caret where the click landed, with an I-beam pointer over the box. Typing, Return, Delete and the arrows edit the text live, Shift and the arrows select, and Space types rather than playing. A drag in the text selects, a double-click selects a word, and a triple-click a paragraph. Edit > Undo takes the typing back a key at a time. A press away from the text ends editing without selecting or moving anything, and the handles return; the next press acts as usual. On a rotated layer the caret and selection turn with the text.
12. The inspector shows the header, the Template gallery with Box, Shadow, Rise, Clean, Offset and Pop, Text, Font, Animate In and Animate Out, and nothing else. A new title looks like Box. Picking Shadow or Rise restyles the clip, rings its tile, and Edit > Undo goes back.
13. With Rise, playing the clip shows each word rising into place at the start and the text lifting away at the end; turning off Animate In or Animate Out stills that end.
14. Creator… opens a window with a preview of the clip's text. Changing a control changes the preview at once; Play loops the motion. Apply to Clip restyles the clip in one undo step. Save as Template adds a tile to the gallery and rings it.
15. The inspector's Text field shows the clip's text. With Editorial, Supersize, Stack or Staircase, right-clicking a word and choosing Accent sets it in the accent, in the field and on the picture; Remove Accent and Clear Accents take it back, and Edit > Undo does too. Typing before or after an accented word keeps it accented, and typing on the picture keeps it too. Stack puts accented words on lines of their own; Staircase steps its lines.
16. Highlight, Karaoke, Glow, Underline and Punch mark one word at a time, moving to the next at an even pace through the clip: Highlight's pill and Underline's line slide along a line and jump between lines; Glow's light hands over. Stagger and Flip bring each word on in turn; Stagger keeps three showing, the oldest lifting off. With Animate In off, Stagger and Flip show their words from the start.
