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
  // The layer whose code is open, its editor, and the controls its source
  // declared when the panel was last built.
  TextLayer *_Nullable _editing;
  CEEditorView *_editor;
  NSTextField *_editingTitle;
  NSButton *_done;
  NSArray<NSString *> *_declared;
}
- (void)refreshPreview;
- (void)layOut;
@end

// Editing a layer's shader: the editor opens under the preview, checks the
// code as typing pauses, marks the first error on its line, and gives the
// layer the code once it compiles, so the preview and the panel's controls
// follow.
@interface TextCreatorView (Code)
- (void)addCodeEditor;
- (void)editLayer:(TextLayer *)layer;
- (void)layOutCodeEditorBetween:(CGFloat)bottom and:(CGFloat)top left:(CGFloat)left right:(CGFloat)right;
@end

NS_ASSUME_NONNULL_END
