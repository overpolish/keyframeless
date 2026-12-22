# InspectorControls

AppKit controls styled for the Motion and Final Cut Pro inspectors. The package handles layout and interaction; the plugin supplies values and handles host APIs, saving, and undo.

## Using the controls

Add the local `InspectorControls` package to your project and link its product into the target that displays the views. It is a static library, so no separate framework needs to be embedded. You can use it from Objective-C or Swift.

```objc
@import InspectorControls;

NSArray *components = @[
  [[ICInspectorComponent alloc] initWithIdentifier:1 label:@"X"
      suffix:@"px" fractionDigits:0],
  [[ICInspectorComponent alloc] initWithIdentifier:2 label:@"Y"
      suffix:@"px" fractionDigits:0]
];
ICInspectorRow *row = [[ICInspectorRow alloc] initWithLabel:@"Position"
    components:components showsLink:NO];
row.onValueCommit = ^(ICValueTextField *field) {
  // field.tag identifies the component. Convert field.doubleValue from display
  // units and commit through this plugin's parameter API.
};
row.onScrubBegin = ^{ /* Begin the plugin's undo group. */ };
row.onScrubEnd = ^{ /* End the plugin's undo group. */ };
```

Rows provide labels, units, numeric fields, an optional link button, and space for the host's keyframe buttons. Fields support click-to-edit, scrubbing, modifier keys, Return/Tab navigation, and clipboard actions. `ICValueTextField` and `ICInspectorTokens` can also be used without a row.

Component identifiers are integers passed through `field.tag`. Set `field.scrubStep` and the number formatter's limits to suit the parameter. Display formatting does not change the stored precision. Scrubbing stops at the limits; reversing direction changes the value immediately.

Rows start blank and disabled. Set values and enabled states after reading them from the host, and skip refreshes while `row.interacting` is true. The plugin handles parameter registration, keyframes, unit conversion, undo, and saving. Use weak references in callbacks that refer to the owning view or adapter.

## Selection and linking

Set `row.keyposeLinked` to show the link badge in the left gutter. This is separate from the proportional-scale button enabled by `showsLink`. The plugin supplies that button's tooltip and accessibility label and handles `onLinkToggle`.

`ICInspectorRow.keyposeLinkColor` sets the badge colour; nil uses the host accent. `ICInspectorTokens.linkGroupColors` provides a palette for linked groups.

Set `componentColorsVisible` when the graph displays the row's curves, including when another row is selected. This colours the axis labels. Selection controls the property label and background; unit suffixes keep their neutral colour.

## Menus and dropdowns

`ICInspectorRow.titleMenuProvider` supplies the menu for right-click or Control-click on the property label. The plugin handles its actions. Numeric fields, axis labels, and native keyframe buttons keep their own interactions.

`ICMenuTextField` offers the same menu hook for a standalone label through `menuProvider`.

`ICMenuToggleView` displays a checkmarked option that keeps its menu open when clicked, optionally led by an icon (`icon`, a template image tinted as its title is, drawn by the view as Final Cut Pro shows no plug-in menu item images) and with a value at its right (`detail`). The plugin handles the `NSMenuItem` action and updates its state. Text starts at 28pt: the native 16pt heading inset plus 12pt.

`ICPopUpButton` is a borderless `NSPopUpButton` with right-aligned text and drawn chevrons. Use its standard item, selection, and target/action APIs. Align its trailing edge with the row's final unit label to line up with numeric fields. Disabled text and chevrons use the shared disabled colour.

## Layout

`ICInspectorLayoutValue` calculates value and suffix frames for vector and slider rows. Every component reserves the same suffix space, including degrees and empty suffixes. Three-axis rows allow for a signed three-digit value at the configured precision, then reduce gaps and label space when necessary. A fixed reference value keeps columns from shifting as values change.

Popup text accounts for the numeric field's text inset. Suffixes are drawn outside the view hierarchy so they do not intercept clicks on the host's keyframe buttons.

Slider rows reserve their value area separately from the track. Changing suffix spacing therefore does not move the track endpoint. The same track and thumb geometry is used for drawing and pointer-to-value conversion.

## Fonts

`ICFontRow` picks a font with two pop-ups, family then face (Regular, Bold, Italic and so on), each menu item drawn in its own face. It shows and reports a face by its PostScript name in `fontName` and `onFontChange`; reading and writing the value stays with the plugin, which should skip refreshes while `interacting` is true. Changing family picks the new family's face nearest to the current one: the same slant first, then the nearest weight. A name the catalog does not hold stays on show, marked missing, so a project from another Mac keeps its font until the user picks one. Closed, each pop-up draws its title in the selected item's face at the readout size (`ICPopUpButton.readoutFont`), so the row previews the font; other pop-ups keep the inspector's readout font. The family menu is filled only when it opens, because drawing every family in its own face loads every font.

`ICFontCatalog.installed` reads this Mac's fonts once per process, leaving out the system's private families. macOS leaves some installed families, such as Courier, out of every font list yet loads them by name, so the installed catalog adds a family the first time one of its faces is asked for. Tests build a catalog from their own faces. `catalogOfFamilies:` makes a catalog of just some families, for a picker limited to the fonts that suit; setting a row's `catalog` changes what its menus offer, and a face outside the new catalog shows as missing. A face a plug-in registered for its own process, such as a variable font's named instance, joins its family even when the system already lists that family without it.

## Icon choices

`ICChoiceRow` shows groups of icon buttons, one option chosen per group, as Final Cut Pro's text inspector shows alignment. Each `ICChoice` is an SF Symbol with the words VoiceOver reads and the tooltip shows. `selectIndex:inGroup:` shows a choice from the host without reporting it, and `onChoice` reports a pick with its group and index; reading and writing the values stays with the plugin.

## Scroll areas

`ICFadingScrollView` scrolls vertically, and its content fades out at an end that has more beyond it, as Screenwide's scroll areas do. The fade is a gradient mask on the clip view rather than a band painted over the content, so it reads the same on any background, and the overlay scroller sits outside it. `ICEdgeFadesAt` gives the fade at each end: up to `ICScrollFadeLength`, 16 points, growing with the first 16 points scrolled from that end so it arrives with the scroll, and none when everything fits. Give it a flipped document view so content starts at the top.

## Cards

`ICCardGrid` shows choices as cards in a grid that scrolls down and fades at its edges, sized once by the rows it shows, since a host sizes an inspector view only once. Its columns follow its width: as many as fit at `ICInspectorCardMinimumWidth`, widened so each row spans the grid exactly, with column edges rounded one by one (`ICCardColumnsForWidth`, `ICCardFrame`). An `isShown` block filters the cards, and when cards exist but none show, an `ICEmptyState` (an SF Symbol over a message) stands in their place. Each `ICCard` is a picture the consumer draws through `imageProvider`, asked again only when its size or scale changes, on a rounded card that fills its frame, with its title beneath and a ring in the host's accent inside its edge when selected. A `menuProvider` gives a card a context menu on a right-click or Control-click; a Control-click opens it rather than picking the card. A `badgeSymbolName` marks the card with an SF Symbol on a small dark disc in its top-right corner. A `movingImageProvider` plays the card's picture at 30 frames a second while the pointer rests on it, drawing each frame at once since a host may run no draw cycle of its own, and the still picture comes back when the pointer leaves. Scrolling a grid stops a playing card the scroll moves from under the pointer, as the system says the pointer left only once the pointer itself moves.

## Forms

`ICHostCursor` returns one of the host's cursors by the name LunaKit's `LKCursor.plist` or `SRCursor.plist` gives it, read with its hotspot from the Final Cut Pro or Motion installed; `ICResizeLeftRightCursor` is the one for dragging an edge sideways, AppKit's like it without a host, and `ICKeyframeCursor` the timeline's pointer with a keyframe diamond below it, the arrow without a host.

`ICColorRow` shows a colour as a swatch and a hex field; with `opensColorPanel` its swatch, an `ICColorWell` drawn over a checkerboard so transparency shows, opens the shared colour panel as a child of the row's window and reports each change while it is dragged. It is off by default, as a host's remote window may not show the panel. `ICTabBar` is a bar of tabs along the bottom of a panel, each an SF Symbol over its title sharing the bar's width, or with `vertical` a column down its side, `ICTabBarSidebarWidth` wide, each tab a row with its symbol beside its title stacked from the top (`verticalHeight`), so the tabs stay put however tall the panel is, its fills `ICTabBarSideInset` in from the panel's edge and reaching the column's own, so the controls beside it can start as far past it, and its symbols in line with the panel's title; the selected one is in white on a rounded fill of the host's accent that slides over to a picked tab, and an unknown symbol shows a fallback. `ICKeyframeControls` draws Final Cut Pro's keyframe controls for a parameter, to the inspector's own measures: previous and next keyframe arrows, shown while there is a keyframe that way, and a diamond that adds a keyframe, or, amber on one, deletes it, lighter under the pointer and darker pressed, with a plus or a minus for what a click does. The diamond is a dark outline until a parameter is animated, and shows its plus or minus while the pointer is over the parameter's row (`revealed`). What a press does is the host's, and a right click or Control-click on the diamond opens the menu the host gives (`diamondMenu`). On a keyframe the amber diamond takes Final Cut Pro's Video Animation shape from `arrival` and `departure`, its left and right halves: each a point, round or square as Final Cut Pro draws them, a spring's bulge or a bounce's two humps for a transition, or a square edged with a wave, an even zigzag or an uneven one for motion during a hold (`ICKeyframeShapes.m`), all but the point a little wider, with a fine gap between halves that differ. `ICKeyframeDrawGlyph` (`ICKeyframeShapes.h`) draws the same glyph anywhere, as a timing strip draws its keyposes. `ICSpeedIconImage` draws the icons of Final Cut Pro's keyframe Speed menu, Linear, Ease In, Ease Out, Ease Both and Hold, as template images to its measures, and in the same style icons for moves it has none for: Quick, Medium and Slow lengths, Cut, Spring and Bounce arriving at the keyframe's dot, and Wave, Wiggle and Handheld leaving it. `ICTitleBar` is a row's title line: a label, an accessory such as a search field filling the space after it, and a trailing button (`buttonWithTitle:target:action:`), all centred on the line where rows centre their labels. `ICFormRow` lays a label and a control out in the inspector's columns at any width; `ICColorRow` (a swatch and a hex field, in place of a colour well whose panel a host's remote window may not show) and `ICPopUpRow` (a pop-up that shows a value its items lack as an extra item) build on it. `ICSwitchRow` heads a group of rows with the checkbox that turns it on, `ICListItemHeading` heads an item in an ordered list with buttons that move it forward or back and remove it, and `ICHeadingLabel` gives a group's heading. Sliders use `ICSliderRow`. `ICTextArea` is a multi-line text field a fixed number of lines tall, fading past them, with the host's caret and selection colours and the edit shortcuts inspectors miss; the consumer styles the text it shows and builds the menu a right-click opens over the selection or the clicked word.

## Panels

`ICFloatingPanel` is a rounded panel that opens beside an inspector row and stays where the user drags it by its header, which holds a title and a close button above the host's body. `setBodySize:animated:` sizes it to its content, keeping its top-left corner where it is, eased over `ICFloatingPanelResize` while it shows unless the user asked for reduced motion, and it draws its own shadow along its rounded shape in a transparent margin around it, as the window server's shadow squares off at the bottom corners in Final Cut Pro; `panelFrame` is the panel without that margin. It floats as a child window of the inspector's window, above the inspector's level, which it keeps however AppKit resets a child window's level, as clicks reach no control below it. It opens without the keyboard and leaves it with the host for clicks, drags and colour wells, so the host's shortcuts keep working and the next click in the host acts at once; it takes the keyboard only to type into a field (`becomesKeyOnlyIfNeeded`, with `ICValueTextField` making its window key as editing begins), where Escape also closes it. Its header and `ICColorWell` act on the first click, as AppKit's own controls do; while it has the keyboard, Command-Z, Shift-Command-Z and Space (outside a text field) go to the host through `onUndo`, `onRedo` and `onTogglePlayback`, as the host's own shortcuts cannot reach a plug-in's window. `ICFloatingPanelFrame` places it: at a remembered top-left corner when enough of it lands on a screen, otherwise level with the anchor's top and to its left, or to its right when there is no room. Dragging follows the cursor through event monitors, since in a plug-in's process the window server will not run a window drag and few of a drag's events reach the panel. `ICToggleRow` is a row of switches, each on or off by itself, as titled buttons a little apart, the last ending on the inspector's value edge, those on in the host's accent; showing a state reports nothing, and a click reports only the switch it flipped. `ICMakeInspectorButton` makes every on-off button in a row, the panel row's included, so their bezels draw alike and line up; it makes an `ICInspectorButton`, lit in the host's accent only while on, as a bezel colour would otherwise tint it whatever its state. `ICPillStripRow` chooses one of a list of words: pills in one line ending on the value edge and running back to the value column, past which they scroll sideways in an `ICFadingScrollView` made horizontal and fading at an end with more beyond, the chosen one lit as an `ICInspectorButton` and scrolled into view when set, leaving the host's keyframe gutter free for its own controls, as beside a keyframed custom parameter. `ICPanelRow` is a labelled icon button that toggles one, closing it when the row leaves its window; the host keeps where it was last left. Adapted from the archived KeyframelessKit's `KKFloatingPanel`.

## Search

`ICSearchField` is a small search field styled like the value fields: no focus ring, the caret in the host's accent and selections in its selection colour, and Command-A, C, V and X handled in the field, since the host's menu never passes them to an inspector's field editor.

## Header

`ICInspectorHeader` accepts a logo, accessory buttons, and a `menuProvider` block for the settings cog. Without a menu the cog is hidden, and with no controls at all the logo is centred, so the header is branding alone, as Text uses it. The plugin supplies the menu, button states, actions, and undo handling. Keep logo resources in the plugin bundle and use a weak reference to the header in the menu callback.

## Build and test

From the repository root:

```sh
InspectorControls/Tests/run.sh
```

The tests compile the controls with AppKit and CoreGraphics under AddressSanitizer and UndefinedBehaviorSanitizer: slider geometry, row configuration and layout, the header, value-field focus, the font row (family sorting, nearest faces across families, stored and missing faces, choices and layout), scroll fades (the fade at each end as the view scrolls, and none when the content fits), the search field (no focus ring, accent caret and selection), card grids (columns spanning the width, filtering and the empty state, picks and one draw per size), form rows (hex colours, colour wells reporting through their row, tab bars selecting and reporting once, keyframe controls always showing the diamond, the arrows only where they apply, answering only parts shown, and opening the host's menu from a right click on the diamond only, pop-ups with any value, switches, list headings and title bars lining up), and the text area (edits reported, outside text silent, styling kept, editing state and host colours). Host writes, undo and refresh belong to the plugin's own tests. Check event handling and visual alignment in Motion and FCP as well; and the floating panel: placement beside its anchor or at a remembered place still on screen, staying above the inspector's level when attached, its parent reordered or its level set lower, its row toggling it, Escape, the close button and the row leaving closing it, Undo, Redo and Space going to the host only for keys pressed in the panel and Space staying a field's, dragging following the cursor and reporting where it settled, its own shadow with clicks in its margin finding no view, and a row sized by constraints, as an inspector sizes it, still laying out its label and its button ending on the inspector's value edge, and a panel sized to its body keeping its top-left corner; and the toggle row: independent switches, quiet showing, one flip reported for the switch flipped, the host's accent only while a switch is on, and the last switch ending on the value edge where the panel row's button ends when constraints size the rows; and the pill strip: one lit pill, shown without reporting, a pick reported and kept lit, pills rebuilt only for new titles, the lit pill scrolled into view and the fades following, pills that fit ending on the value edge, and nothing drawn in the host's keyframe gutter.

Value fields and popup triggers accept a `contextMenuProvider` for right-click and Control-click menus. `ICAppendDefaultMenuItems` adds Set Default and Restore Factory Default actions to a consumer-owned menu. The consumer supplies the action target, context, storage, and host refresh handling.

Numeric fields use the displayed text bounds for click-to-edit and scrubbing. Clicking blank space, including unused space inside a field, commits the current edit and clears focus. Editing hit bounds follow the field editor’s glyph layout, including horizontal scrolling.

The arrow cursor covers unused numeric-field space; the I-beam is limited to the displayed text, including during editing. Row menus are available from the label, axis labels, numeric fields, and row background. A field may override its row menu with its own provider.

The active field editor handles blank-space clicks directly and forwards right-click to its owning field. This keeps focus dismissal independent of app-local event monitors and keeps context menus attached to the field when editing ends.
