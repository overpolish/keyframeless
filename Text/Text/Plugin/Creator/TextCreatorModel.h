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
@property(nonatomic) TextOutlineLook outline;
@property(nonatomic) TextShadowLook shadow;
@property(nonatomic) TextGlowLook glow;
@property(nonatomic) TextBackgroundLook background;
@property(nonatomic) TextMotionPhase *inPhase;
@property(nonatomic) TextMotionPhase *outPhase;
- (TextTemplate *)templateWithIdentifier:(NSString *)identifier number:(NSInteger)number;
@end

// A new template's identifier and number: the name in lower case with
// dashes, made unique by a random suffix, and a number past the bundled
// ones' that a saved template is unlikely to share.
NSString *TextNewTemplateIdentifier(NSString *name);
NSInteger TextNewTemplateNumber(void);

NS_ASSUME_NONNULL_END
