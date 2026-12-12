/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextEditing.h"
#import "TextOSC.h"
#import "TextState.h"

NS_ASSUME_NONNULL_BEGIN

// The text's box, then each point a layer's shader declares, in stack order.
enum { TextOSCPartText = 1, TextOSCPartFirstPoint = 2 };

// What a point drag measures from, kept at the press.
@interface TextPointPress : NSObject
- (instancetype)initWithLook:(TextLook *)look layer:(NSUInteger)layer parameter:(SSParameter *)parameter centre:(CGPoint)centre em:(CGFloat)em;
@property(nonatomic, readonly) TextLook *look;
@property(nonatomic, readonly) NSUInteger layer;
@property(nonatomic, readonly) SSParameter *parameter;
@property(nonatomic, readonly) CGPoint centre;
@property(nonatomic, readonly) CGFloat em;
@end

// Editing state. Control callbacks arrive on several threads, so every read
// and write of it holds @synchronized(self). The host keeps a control per
// viewer, so each edits on its own.
@interface TextOSC ()
@property(nonatomic) BOOL editing;
// The current press places the caret or selects rather than moving the box.
@property(nonatomic) BOOL selecting;
@property(nonatomic) TextSelection selection;
// The point drag under way, if any.
@property(atomic, nullable) TextPointPress *pointPress;
@end

@interface TextOSC (Editing)
- (BOOL)isEditing;
- (BOOL)isSelecting;
// Takes a press on the text that edits: the double-click that opens editing,
// or any press while editing. Returns NO for a press that moves the box.
- (BOOL)beginEditingPress:(OSCDrag)drag text:(NSString *)text layout:(nullable TextLayout *)layout;
// The pointer moved during an editing press: the caret follows it, keeping
// the press's anchor.
- (BOOL)extendSelection:(OSCDrag)drag atTime:(CMTime)time;
@end

// A handle for each `#point` a layer's shader declares, where the shader
// receives it: the text box's centre plus its value in ems. Dragging one
// writes the new value into the clip's look.
@interface TextOSC (Points)
- (NSUInteger)pointBoxes:(OSCBox *)boxes capacity:(NSUInteger)capacity state:(TextState *)state layout:(TextLayout *)layout;
- (BOOL)beginPointDrag:(OSCDrag)drag state:(TextState *)state layout:(TextLayout *)layout;
- (BOOL)continuePointDrag:(OSCDrag)drag atTime:(CMTime)time;
@end

NS_ASSUME_NONNULL_END
