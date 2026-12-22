#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/../.." && pwd)
test_tmp=$(mktemp -d -t inspector-controls-tests)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM

for source in ICContextMenu ICDefaultMenu InspectorTokens ICValueTextField ICValueFieldEditor ICValueTextField+Scrub ICValueFieldNavigation ICInspectorRow ICSliderView ICSliderRow ICMenuToggleView ICPopUpButton ICInspectorHeader ICFontCatalog ICFontRow ICChoiceRow ICFadingScrollView ICSearchField ICCard ICCardGrid ICEmptyState ICTitleBar ICFormRow ICColorRow ICPopUpRow ICSwitchRow ICListItemHeading ICTextArea ICFloatingPanel ICFloatingPanel+Drag ICFloatingPanelPlacement ICPanelShadowView ICPanelRow ICToggleRow ICInspectorButton ICPillStripRow ICColorWell ICTabBar ICKeyframeControls ICKeyframeShapes ICSpeedIcon ICHostCursor; do
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
    -fsanitize=address,undefined \
    -I "$root/InspectorControls/Sources/InspectorControls/include" \
    -c "$root/InspectorControls/Sources/InspectorControls/$source.m" \
    -o "$test_tmp/$source.o"
done
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -I "$root/InspectorControls/Sources/InspectorControls/include" \
  -fsanitize=address,undefined \
  -framework AppKit -framework Foundation \
  "$root/InspectorControls/Tests/SliderGeometryTests.m" \
  "$test_tmp/ICSliderView.o" \
  "$test_tmp/InspectorTokens.o" -o "$test_tmp/SliderGeometryTests"
"$test_tmp/SliderGeometryTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/InspectorControlsTests.m" \
  "$test_tmp/InspectorTokens.o" "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueFieldEditor.o" "$test_tmp/ICValueTextField+Scrub.o" "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICInspectorRow.o" \
  "$test_tmp/ICContextMenu.o" "$test_tmp/ICDefaultMenu.o" "$test_tmp/ICPopUpButton.o" "$test_tmp/ICMenuToggleView.o" "$test_tmp/ICSliderView.o" "$test_tmp/ICSliderRow.o" "$test_tmp/ICInspectorHeader.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics \
  -o "$test_tmp/InspectorControlsTests"
"$test_tmp/InspectorControlsTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  -fsanitize=address,undefined \
  -framework AppKit -framework Foundation \
  "$root/InspectorControls/Tests/InspectorHeaderTests.m" \
  "$test_tmp/ICInspectorHeader.o" "$test_tmp/InspectorTokens.o" \
  -o "$test_tmp/InspectorHeaderTests"
"$test_tmp/InspectorHeaderTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/ValueFocusTests.m" \
  "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueFieldEditor.o" "$test_tmp/ICValueTextField+Scrub.o" "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICContextMenu.o" "$test_tmp/InspectorTokens.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics \
  -o "$test_tmp/ValueFocusTests"
"$test_tmp/ValueFocusTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/FontRowTests.m" \
  "$test_tmp/ICFontCatalog.o" "$test_tmp/ICFontRow.o" "$test_tmp/ICPopUpButton.o" "$test_tmp/ICInspectorRow.o" \
  "$test_tmp/InspectorTokens.o" "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueFieldEditor.o" "$test_tmp/ICValueTextField+Scrub.o" \
  "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICContextMenu.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics \
  -o "$test_tmp/FontRowTests"
"$test_tmp/FontRowTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/ChoiceRowTests.m" \
  "$test_tmp/ICChoiceRow.o" "$test_tmp/ICInspectorRow.o" "$test_tmp/InspectorTokens.o" "$test_tmp/ICValueTextField.o" \
  "$test_tmp/ICValueFieldEditor.o" "$test_tmp/ICValueTextField+Scrub.o" "$test_tmp/ICValueFieldNavigation.o" \
  "$test_tmp/ICContextMenu.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics \
  -o "$test_tmp/ChoiceRowTests"
"$test_tmp/ChoiceRowTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/ScrollFadeTests.m" "$test_tmp/ICFadingScrollView.o" \
  -framework AppKit -framework Foundation -framework QuartzCore \
  -o "$test_tmp/ScrollFadeTests"
"$test_tmp/ScrollFadeTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/SearchFieldTests.m" "$test_tmp/ICSearchField.o" "$test_tmp/ICValueFieldEditor.o" \
  "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueTextField+Scrub.o" "$test_tmp/ICValueFieldNavigation.o" \
  "$test_tmp/ICContextMenu.o" "$test_tmp/InspectorTokens.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics \
  -o "$test_tmp/SearchFieldTests"
"$test_tmp/SearchFieldTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/CardGridTests.m" "$test_tmp/ICCard.o" "$test_tmp/ICCardGrid.o" "$test_tmp/ICEmptyState.o" \
  "$test_tmp/ICFadingScrollView.o" "$test_tmp/InspectorTokens.o" \
  -framework AppKit -framework Foundation -framework QuartzCore \
  -o "$test_tmp/CardGridTests"
"$test_tmp/CardGridTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/FormRowsTests.m" "$test_tmp/ICFormRow.o" "$test_tmp/ICColorRow.o" "$test_tmp/ICColorWell.o" "$test_tmp/ICTabBar.o" "$test_tmp/ICKeyframeControls.o" "$test_tmp/ICKeyframeShapes.o" "$test_tmp/ICPopUpRow.o" \
  "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueTextField+Scrub.o" "$test_tmp/ICValueFieldEditor.o" \
  "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICContextMenu.o" \
  "$test_tmp/ICSwitchRow.o" "$test_tmp/ICListItemHeading.o" "$test_tmp/ICTitleBar.o" "$test_tmp/ICPopUpButton.o" \
  "$test_tmp/InspectorTokens.o" \
  -framework AppKit -framework Foundation -framework QuartzCore \
  -o "$test_tmp/FormRowsTests"
"$test_tmp/FormRowsTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/TextAreaTests.m" "$test_tmp/ICTextArea.o" "$test_tmp/ICFadingScrollView.o" \
  "$test_tmp/ICValueFieldEditor.o" "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueTextField+Scrub.o" \
  "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICContextMenu.o" "$test_tmp/InspectorTokens.o" \
  -framework AppKit -framework Foundation -framework QuartzCore -framework CoreGraphics \
  -o "$test_tmp/TextAreaTests"
"$test_tmp/TextAreaTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" -I "$root/InspectorControls/Sources/InspectorControls" \
  "$root/InspectorControls/Tests/FloatingPanelTests.m" "$test_tmp/ICFloatingPanel.o" "$test_tmp/ICFloatingPanel+Drag.o" \
  "$test_tmp/ICColorWell.o" "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueFieldEditor.o" "$test_tmp/ICValueTextField+Scrub.o" "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICContextMenu.o" "$test_tmp/ICFloatingPanelPlacement.o" "$test_tmp/ICPanelShadowView.o" "$test_tmp/ICPanelRow.o" "$test_tmp/ICInspectorButton.o" \
  "$test_tmp/ICFormRow.o" "$test_tmp/InspectorTokens.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics \
  -o "$test_tmp/FloatingPanelTests"
"$test_tmp/FloatingPanelTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/ToggleRowTests.m" "$test_tmp/ICToggleRow.o" "$test_tmp/ICInspectorRow.o" "$test_tmp/ICInspectorButton.o" \
  "$test_tmp/ICPanelRow.o" "$test_tmp/ICFloatingPanel.o" "$test_tmp/ICFloatingPanel+Drag.o" "$test_tmp/ICFloatingPanelPlacement.o" "$test_tmp/ICPanelShadowView.o" "$test_tmp/ICFormRow.o" \
  "$test_tmp/InspectorTokens.o" "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueFieldEditor.o" \
  "$test_tmp/ICValueTextField+Scrub.o" "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICContextMenu.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics \
  -o "$test_tmp/ToggleRowTests"
"$test_tmp/ToggleRowTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/PillStripTests.m" "$test_tmp/ICPillStripRow.o" \
  "$test_tmp/ICInspectorButton.o" "$test_tmp/ICFadingScrollView.o" "$test_tmp/ICInspectorRow.o" "$test_tmp/InspectorTokens.o" \
  "$test_tmp/ICValueTextField.o" "$test_tmp/ICValueFieldEditor.o" "$test_tmp/ICValueTextField+Scrub.o" \
  "$test_tmp/ICValueFieldNavigation.o" "$test_tmp/ICContextMenu.o" \
  -framework AppKit -framework Foundation -framework CoreGraphics -framework QuartzCore \
  -o "$test_tmp/PillStripTests"
"$test_tmp/PillStripTests"
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror \
  -fsanitize=address,undefined \
  -I "$root/InspectorControls/Sources/InspectorControls/include" \
  "$root/InspectorControls/Tests/HostCursorTests.m" "$test_tmp/ICHostCursor.o" \
  -framework AppKit -framework Foundation \
  -o "$test_tmp/HostCursorTests"
"$test_tmp/HostCursorTests"
