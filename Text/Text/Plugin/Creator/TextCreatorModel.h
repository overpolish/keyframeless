/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextTemplate.h"

NS_ASSUME_NONNULL_BEGIN

// The style the Creator edits, field by field, turned back into a template
// to apply or save. Motion is picked from the presets
// (TextMotionPresets.h); a template whose motion matches none keeps it
// until another preset is picked.
@interface TextCreatorModel : NSObject
- (instancetype)initWithTemplate:(TextTemplate *)textTemplate;
@property(nonatomic, copy) NSString *name;
@property(nonatomic, copy) NSString *fontName;
@property(nonatomic) TextColour textColour;
@property(nonatomic) TextAlignment alignment;
@property(nonatomic) TextAnchor anchor;
// In ems.
@property(nonatomic) CGFloat lineSpacing;
// A percentage of the type size.
@property(nonatomic) CGFloat tracking;
@property(nonatomic) BOOL allCaps;
// The accent, kept whole while switched off so switching it back restores it.
@property(nonatomic) BOOL accentOn;
@property(nonatomic, copy) NSString *accentFontName;
@property(nonatomic) CGFloat accentScale;
@property(nonatomic) BOOL accentColoured;
@property(nonatomic) TextColour accentColour;
@property(nonatomic) TextArrangement arrangement;
// A staircase's step, in ems.
@property(nonatomic) CGFloat step;
// How the look follows the words as they are said (TextWords in TextLook.h).
@property(nonatomic) BOOL revealWords;
@property(nonatomic) NSUInteger visibleWords;
@property(nonatomic) BOOL saidColoured;
@property(nonatomic) TextColour saidColour;
// The look's layers, back to front, edited in place.
@property(nonatomic, readonly) NSMutableArray<TextLayer *> *layers;
// Adds `layer` where its kind usually belongs: a background at the back, a
// face at the front, anything else just behind the frontmost face.
- (void)addLayer:(TextLayer *)layer;
// Moves layer `index` one place towards the front, or the back when
// `forward` is NO; does nothing at either end.
- (void)moveLayerAtIndex:(NSUInteger)index forward:(BOOL)forward;
@property(nonatomic) TextMotionPhase *inPhase;
// Word tracks only (TextMotion.h).
@property(nonatomic) TextMotionPhase *wordsPhase;
@property(nonatomic) TextMotionPhase *holdPhase;
@property(nonatomic) TextMotionPhase *outPhase;
@property(nonatomic) TextMotionBlur motionBlur;
- (TextTemplate *)templateWithIdentifier:(NSString *)identifier number:(NSInteger)number;
// Takes every setting of `textTemplate`'s style in place of its own, keeping
// its name.
- (void)takeStyleOf:(TextTemplate *)textTemplate;
// Takes a style pasted in from elsewhere as takeStyleOf does, keeping the one
// it replaces so undoPaste can bring it back; forgetPaste lets it go once the
// pasted style is changed, as the change is then what an undo would lose.
- (void)pasteStyleOf:(TextTemplate *)textTemplate;
@property(nonatomic, readonly) BOOL canUndoPaste;
- (void)undoPaste;
- (void)forgetPaste;
@end

// A new template's identifier and number: the name in lower case with
// dashes, made unique by a random suffix, and a number past the bundled
// ones' that a saved template is unlikely to share.
NSString *TextNewTemplateIdentifier(NSString *name);
NSInteger TextNewTemplateNumber(void);

NS_ASSUME_NONNULL_END
