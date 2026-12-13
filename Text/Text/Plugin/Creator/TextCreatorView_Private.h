/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import CodeEditor;
@import InspectorControls;

#import "TextCreatorPanel.h"
#import "TextCreatorView.h"
#import "TextState.h"

NS_ASSUME_NONNULL_BEGIN

// The picture of the clip in the style being made, still or playing.
@interface TextCreatorPreview : NSView
@property(nonatomic, nullable) TextState *state;
// The frame the state is shown in, smaller than a whole 1080p frame when
// zoomed in on the text.
@property(nonatomic) CGSize pictureFrame;
@end

@interface TextCreatorView () {
 @package
  TextCreatorModel *_model;
  NSString *_text;
  CGFloat _size;
  TextCreatorPreview *_preview;
  NSButton *_play, *_apply, *_save;
  NSTextField *_status;
  ICFadingScrollView *_scroll;
  TextCreatorPanel *_panel;
  NSTimer *_timer;
  CFTimeInterval _playStart;
  // The layer whose code shows, or the motion when `_editingMotion`, the
  // editor, and the controls the layer's source declared when the panel was
  // last built.
  TextLayer *_Nullable _editing;
  BOOL _editingMotion;
  CEEditorView *_editor;
  NSArray<NSString *> *_declared;
}
- (void)refreshPreview;
- (void)layOut;
@end

// The layers' shaders, always showing under the preview: a tab for each
// layer, front first as the panel lists them, then a Motion tab holding the
// style's motion as JSON (TextCreatorMotion.h). The code is checked as typing
// pauses, the first error marked on its line, and code that compiles becomes
// the layer's own, as motion that reads becomes the style's, so the preview
// and the panel follow.
@interface TextCreatorView (Code)
- (void)addCodeEditor;
// Shows `layer`'s code, picking its tab.
- (void)editLayer:(TextLayer *)layer;
// Follows the stack after layers are added, removed or moved, keeping the
// layer showing when it is still there.
- (void)refreshCodeTabs;
- (void)layOutCodeEditorBetween:(CGFloat)bottom and:(CGFloat)top left:(CGFloat)left right:(CGFloat)right;
// A change after a paste keeps it: Undo Paste turns back into Paste Style.
- (void)forgetPaste;
@end

NS_ASSUME_NONNULL_END
