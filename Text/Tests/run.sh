#!/bin/sh
# Lay text out and draw it for whole frames and for tiles, without a host or a GPU.
# FxPlug's headers declare the state's parameter reads; nothing links FxPlug.
set -eu
plugin=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
sources="$plugin/Text/Plugin"
test_tmp=$(mktemp -d -t text-layout)
trap 'rm -rf "$test_tmp"' EXIT HUP INT TERM
sdk=/Library/Developer/SDKs/FxPlug.sdk/Library/Frameworks
inspector="$plugin/../InspectorControls/Sources/InspectorControls"
host="$plugin/../PluginHost/Sources/PluginHost"
render="$plugin/../RenderSupport/Sources/RenderSupport"
shaders="$plugin/../ShaderSupport/Sources/ShaderSupport"
editor="$plugin/../CodeEditor/Sources/CodeEditor"
pose_lanes="$plugin/../PoseLanes/Sources/PoseLanes"
timing="$plugin/../MotionTiming/Sources/MotionTiming"
third_party="$plugin/../ThirdParty"
[ -f "$third_party/build/lib/libshadertranspiler.a" ] || "$third_party/build-transpiler.sh"
# Plug-in sources import these packages as modules, so each gets a module map.
for package in InspectorControls:"$inspector" PluginHost:"$host" RenderSupport:"$render" ShaderSupport:"$shaders" CodeEditor:"$editor" PoseLanes:"$pose_lanes" MotionTiming:"$timing"; do
  printf 'module %s { umbrella header "%s/include/%s.h" export * }\n' "${package%%:*}" "${package#*:}" "${package%%:*}" \
    > "$test_tmp/${package%%:*}.modulemap"
done
modules="-I $inspector/include -fmodule-map-file=$test_tmp/InspectorControls.modulemap
  -I $host/include -fmodule-map-file=$test_tmp/PluginHost.modulemap
  -I $render/include -fmodule-map-file=$test_tmp/RenderSupport.modulemap
  -I $shaders/include -fmodule-map-file=$test_tmp/ShaderSupport.modulemap
  -I $editor/include -fmodule-map-file=$test_tmp/CodeEditor.modulemap
  -I $pose_lanes/include -fmodule-map-file=$test_tmp/PoseLanes.modulemap
  -I $timing/include -fmodule-map-file=$test_tmp/MotionTiming.modulemap"
# PoseLanes keeps the Style slots' keyframes and samples them through
# MotionTiming, whose one C file is built once.
xcrun clang -std=c17 -I "$timing/include" -c "$timing/MotionTiming.c" -o "$test_tmp/MotionTiming.o"
slot_sources="$pose_lanes/KFPose.m $pose_lanes/KFSlotPool.m $pose_lanes/KFSlotRecord.m $pose_lanes/KFSlotEdits.m
  $test_tmp/MotionTiming.o"
# The transpiler's one C++ file is built once and linked with glslang and
# SPIRV-Cross into every suite that renders or reads shader layers.
xcrun clang++ -std=c++17 -fobjc-arc -I "$shaders/include" -I "$shaders" \
  -I "$third_party/build/include" -c "$shaders/SSTranspiler.mm" -o "$test_tmp/SSTranspiler.o"
shader_support="$shaders/SSDirectives.m $shaders/SSShader.m $shaders/SSPipelines.m $test_tmp/SSTranspiler.o
  -L $third_party/build/lib -lshadertranspiler -lc++"
# RenderSupport's shaders, compiled as the plug-in's library would hold them.
xcrun -sdk macosx metal -c "$plugin/../RenderSupport/Shaders/RenderSupport.metal" -o "$test_tmp/RenderSupport.air"
xcrun -sdk macosx metallib "$test_tmp/RenderSupport.air" -o "$test_tmp/RenderSupport.metallib"
inspector_sources="$inspector/ICFontRow.m $inspector/ICFontCatalog.m $inspector/ICPopUpButton.m $inspector/ICChoiceRow.m $inspector/ICInspectorHeader.m
  $inspector/ICInspectorRow.m $inspector/InspectorTokens.m $inspector/ICValueTextField.m $inspector/ICValueFieldEditor.m
  $inspector/ICValueTextField+Scrub.m $inspector/ICValueFieldNavigation.m $inspector/ICContextMenu.m
  $inspector/ICFadingScrollView.m $inspector/ICSearchField.m $inspector/ICCard.m $inspector/ICCardGrid.m
  $inspector/ICEmptyState.m $inspector/ICTitleBar.m $inspector/ICFormRow.m $inspector/ICColorRow.m $inspector/ICColorWell.m $inspector/ICTabBar.m $inspector/ICKeyframeControls.m $inspector/ICKeyframeShapes.m $inspector/ICSpeedIcon.m $pose_lanes/KFKeyposeMenu.m $pose_lanes/KFKeyposeEdges.m $pose_lanes/KFTimingStrip.m $pose_lanes/KFTimingStrip+Interaction.m $inspector/ICPopUpRow.m
  $inspector/ICFloatingPanel.m $inspector/ICFloatingPanel+Drag.m $inspector/ICHostCursor.m $inspector/ICFloatingPanelPlacement.m $inspector/ICPanelShadowView.m $inspector/ICPanelRow.m $inspector/ICToggleRow.m $inspector/ICInspectorButton.m
  $inspector/ICPillStripRow.m
  $inspector/ICSwitchRow.m $inspector/ICListItemHeading.m $inspector/ICSliderRow.m $inspector/ICSliderView.m $inspector/ICMenuToggleView.m $inspector/ICTextArea.m"
text_rows="$sources/Inspector/TextFontRow.m"
look_sources="$sources/Look/TextLook.m $sources/Look/TextLayer.m $sources/Look/TextExposure.m $sources/Look/TextLookJSON.m $sources/Look/TextMotion.m $sources/Look/TextCharacterMotion.m $sources/Look/TextMotionJSON.m $sources/Look/TextLayerMotion.m
  $sources/Look/TextMotionPresets.m $sources/Look/TextMarkup.m $sources/Look/TextSpeech.m $sources/Look/TextShaderLibrary.m $sources/Look/TextTemplate.m $sources/Look/TextTemplateLibrary.m $sources/Look/TextFonts.m $sources/Look/TextStrokeFont.m $sources/Look/TextGlyphStrokes.m $sources/Look/TextGlyphSkeleton.m"
layout_sources="$sources/Layout/TextLayout.m $sources/Layout/TextLayout+Glyphs.m $sources/Layout/TextStyle.m
  $sources/Layout/TextArrangement.m"
render_sources="$sources/Render/TextScene.m $sources/Render/TextScene+Said.m $sources/Render/TextScene+Characters.m $sources/Render/TextRaster.m
  $sources/Render/TextShaderHost.m $sources/Render/TextShaderStrokes.m $sources/Render/TextChain.m $sources/Render/TextLayerValues.m $sources/Render/TextInputs.m $sources/Render/TextStrokes.m $sources/Render/TextStrokeOwners.m $sources/Render/TextMotionBlur.m
  $sources/Render/TextPreview.m $render/RSPasses.m $render/RSMetal.m"
includes="-I $sources/Core -I $sources/Layout -I $sources/Look -I $sources/Render -I $sources/Creator"

# KF_TEST_WRAP runs the benchmark or the parameter export under a tool, such
# as `leaks --atExit --`.
#
# Each bundled template's pose and render time at 4K, and whether memory grows
# over many frames, built optimised and without sanitisers, which would skew it.
if [ "${KF_TEST_SUITES:-}" = Benchmark ]; then
  # shellcheck disable=SC2086
  xcrun clang -O2 -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-function \
    $includes -I "$plugin/Tests" -F "$sdk" $modules \
    -framework Foundation -framework CoreText -framework CoreGraphics -framework CoreMedia -framework Metal \
    -framework Accelerate -framework AppKit \
    "$plugin/Tests/Benchmark.m" "$sources/Core/TextState.m" "$sources/Core/TextStyleSlots.m" "$sources/Core/TextSaidWordValue.m" $slot_sources $layout_sources $render_sources $look_sources $shader_support \
    -o "$test_tmp/Benchmark"
  # shellcheck disable=SC2086
  KF_TEMPLATES="$sources/Resources/Templates" KF_FONTS="$sources/Resources/Fonts" KF_SHADERS="$sources/Resources/Shaders" \
    KF_METALLIB="$test_tmp/RenderSupport.metallib" ${KF_TEST_WRAP:-} "$test_tmp/Benchmark"
  exit 0
fi

# The parameter registration as JSON for scripts/motion-template.py, built from
# the plug-in's own sources. It links FxPlug for its error domain, so it runs
# against the framework Apple installs.
if [ "${KF_TEST_SUITES:-}" = ParameterExport ]; then
  # shellcheck disable=SC2086
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter \
    $includes -I "$sources/Inspector" -F "$sdk" $modules \
    -framework AppKit -framework Foundation -framework CoreText -framework CoreGraphics -framework CoreMedia \
    -framework Metal -framework FxPlug -framework Accelerate -framework QuartzCore \
    "$plugin/Tests/ParameterExport.m" "$sources/Core/TextPlugin.m" "$sources/Core/TextRenderStats.m" "$sources/Core/TextState.m" "$sources/Core/TextStyleSlots.m" \
    "$sources/Core/TextTemplateWrite.m" "$sources/Render/TextRenderer.m" $render_sources $layout_sources \
    $look_sources $shader_support $text_rows "$sources/Inspector/TextTemplateRow.m" "$sources/Inspector/TextTextRow.m" "$sources/Inspector/TextStyleRow.m" "$sources/Inspector/TextStyleRow+Keyframes.m" "$sources/Inspector/TextStylePanel.m" "$sources/Inspector/TextStylePanel+Rows.m" "$sources/Inspector/TextStylePanel+Keyframes.m" "$sources/Inspector/TextSlotRow.m" "$sources/Inspector/TextAnimateRow.m" "$sources/Inspector/TextSaidWordRow.m" "$sources/Core/TextSaidWordValue.m" $slot_sources \
    "$sources/Creator"/*.m "$host"/*.m $inspector_sources "$editor"/*.m -o "$test_tmp/ParameterExport"
  # shellcheck disable=SC2086
  DYLD_FRAMEWORK_PATH=/Library/Developer/Frameworks ${KF_TEST_WRAP:-} "$test_tmp/ParameterExport" "$1"
  exit 0
fi

# Layout, looks, templates, motion and drawing, without a host or a GPU.
for suite in LayoutTests RasterTests LookTests MotionTests StyleTests MarkupTests SpeechTests ShaderLayerTests MotionBlurTests CharacterTests PenTests; do
  # shellcheck disable=SC2086
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-function -fsanitize=address,undefined \
    $includes -I "$plugin/Tests" -F "$sdk" $modules \
    -framework Foundation -framework CoreText -framework CoreGraphics -framework CoreMedia -framework Metal \
    -framework Accelerate -framework AppKit \
    "$plugin/Tests/$suite.m" "$sources/Core/TextState.m" "$sources/Core/TextStyleSlots.m" "$sources/Core/TextSaidWordValue.m" $slot_sources "$sources/Creator/TextCreatorModel.m" "$sources/Creator/TextCreatorMotion.m" "$sources/Creator/TextMotionCompletions.m" \
    "$sources/Creator/TextStyleExchange.m" "$sources/Creator/TextAuthoringGuide.m" "$sources/Creator/TextShaderVocabulary.m" \
    "$editor/CECompletion.m" \
    $layout_sources $render_sources $look_sources $shader_support \
    -o "$test_tmp/$suite"
  KF_TEMPLATES="$sources/Resources/Templates" KF_FONTS="$sources/Resources/Fonts" KF_SHADERS="$sources/Resources/Shaders" \
    KF_METALLIB="$test_tmp/RenderSupport.metallib" "$test_tmp/$suite"
done

# The on-screen control's drags, as geometry: no host needed.
xcrun clang -fobjc-arc -Wall -Wextra -Werror -fsanitize=address,undefined \
  -I "$sources/Core" -I "$sources/Layout" -I "$sources/OSC" -I "$plugin/../OnScreenControls/Sources/OnScreenControls/include" \
  -framework Foundation -framework CoreText -framework CoreGraphics \
  "$plugin/Tests/DragTests.m" "$sources/OSC/TextDrag.m" "$sources/Layout/TextLayout.m" "$sources/Layout/TextStyle.m" \
  -o "$test_tmp/DragTests"
"$test_tmp/DragTests"

# Editing on the picture: caret geometry and keys, no host needed.
xcrun clang -fobjc-arc -Wall -Wextra -Werror -Wno-unused-function -fsanitize=address,undefined \
  -I "$sources/Core" -I "$sources/Layout" -I "$sources/OSC" \
  -framework AppKit -framework Foundation -framework CoreText -framework CoreGraphics \
  "$plugin/Tests/EditingTests.m" "$sources/OSC/TextEditing.m" "$sources/Layout/TextLayout.m" \
  "$sources/Layout/TextLayout+Editing.m" "$sources/Layout/TextStyle.m" \
  -o "$test_tmp/EditingTests"
"$test_tmp/EditingTests"

# The inspector rows against a host double, built with the packages they use.
for suite in FontRowTests; do
  # shellcheck disable=SC2086
  xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
    $includes -I "$sources/Inspector" -I "$plugin/Tests" -F "$sdk" $modules \
    -framework AppKit -framework Foundation -framework CoreMedia -framework CoreText -framework QuartzCore \
    "$plugin/Tests/$suite.m" "$plugin/Tests/InspectorHost.m" "$sources/Core/TextSaidWordValue.m" $slot_sources $text_rows $look_sources $shader_support $layout_sources \
    "$host"/*.m $inspector_sources -o "$test_tmp/$suite"
  KF_FONTS="$sources/Resources/Fonts" KF_TEMPLATES="$sources/Resources/Templates" KF_SHADERS="$sources/Resources/Shaders" \
    "$test_tmp/$suite"
done
# shellcheck disable=SC2086
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  $includes -I "$sources/Inspector" -I "$plugin/Tests" -F "$sdk" $modules \
  -framework AppKit -framework Foundation -framework CoreMedia -framework CoreText -framework QuartzCore \
  "$plugin/Tests/TextRowTests.m" "$plugin/Tests/InspectorHost.m" "$sources/Core/TextSaidWordValue.m" $slot_sources "$sources/Inspector/TextTextRow.m" \
  $look_sources $shader_support $layout_sources "$host"/*.m $inspector_sources \
  -o "$test_tmp/TextRowTests"
KF_SHADERS="$sources/Resources/Shaders" "$test_tmp/TextRowTests"
# shellcheck disable=SC2086
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  $includes -I "$sources/Inspector" -I "$plugin/Tests" -F "$sdk" $modules \
  -framework AppKit -framework Foundation -framework CoreMedia -framework CoreText -framework QuartzCore \
  "$plugin/Tests/AnimateRowTests.m" "$plugin/Tests/InspectorHost.m" "$sources/Core/TextSaidWordValue.m" $slot_sources "$sources/Inspector/TextAnimateRow.m" \
  "$host"/*.m $inspector_sources -o "$test_tmp/AnimateRowTests"
# shellcheck disable=SC2086
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  $includes -I "$sources/Inspector" -I "$plugin/Tests" -F "$sdk" $modules \
  -framework AppKit -framework Foundation -framework CoreMedia -framework CoreText -framework QuartzCore \
  "$plugin/Tests/SaidWordRowTests.m" "$plugin/Tests/InspectorHost.m" "$sources/Core/TextSaidWordValue.m" $slot_sources "$sources/Inspector/TextSaidWordRow.m" \
  $look_sources $shader_support $layout_sources "$host"/*.m $inspector_sources -o "$test_tmp/SaidWordRowTests"
# shellcheck disable=SC2086
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  $includes -I "$sources/Inspector" -I "$plugin/Tests" -F "$sdk" $modules \
  -framework AppKit -framework Foundation -framework CoreMedia -framework CoreText -framework QuartzCore \
  "$plugin/Tests/StylePanelTests.m" "$plugin/Tests/InspectorHost.m" "$sources/Core/TextSaidWordValue.m" $slot_sources "$sources/Core/TextStyleSlots.m" \
  "$sources/Inspector/TextStyleRow.m" "$sources/Inspector/TextStyleRow+Keyframes.m" "$sources/Inspector/TextStylePanel.m" "$sources/Inspector/TextStylePanel+Rows.m" "$sources/Inspector/TextStylePanel+Keyframes.m" \
  $look_sources $shader_support $layout_sources "$host"/*.m $inspector_sources -o "$test_tmp/StylePanelTests"
# shellcheck disable=SC2086
xcrun clang -fobjc-arc -fmodules -Wall -Wextra -Werror -Wno-unused-parameter -fsanitize=address,undefined \
  $includes -I "$sources/Inspector" -I "$plugin/Tests" -F "$sdk" $modules \
  -framework AppKit -framework Foundation -framework CoreMedia -framework CoreText -framework QuartzCore \
  -framework CoreGraphics -framework Metal -framework Accelerate \
  "$plugin/Tests/StyleSlotTests.m" "$plugin/Tests/InspectorHost.m" "$sources/Core/TextSaidWordValue.m" $slot_sources "$sources/Core/TextStyleSlots.m" \
  "$sources/Core/TextState.m" "$sources/Creator/TextCreatorModel.m" "$sources/Creator/TextCreatorMotion.m" "$sources/Creator/TextMotionCompletions.m" \
  "$sources/Creator/TextStyleExchange.m" "$sources/Creator/TextAuthoringGuide.m" "$sources/Creator/TextShaderVocabulary.m" "$editor/CECompletion.m" \
  $render_sources $look_sources $shader_support $layout_sources "$host"/*.m $inspector_sources -o "$test_tmp/StyleSlotTests"
KF_SHADERS="$sources/Resources/Shaders" "$test_tmp/SaidWordRowTests"
KF_SHADERS="$sources/Resources/Shaders" KF_TEMPLATES="$sources/Resources/Templates" "$test_tmp/StylePanelTests"
KF_SHADERS="$sources/Resources/Shaders" "$test_tmp/StyleSlotTests"
"$test_tmp/AnimateRowTests"
