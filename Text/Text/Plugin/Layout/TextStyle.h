/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreText/CoreText.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Straight-alpha RGBA as the host's colour parameter gives it, 0 to 1.
typedef struct {
  CGFloat red, green, blue, alpha;
} TextColour;

// How the text looks, independent of where it sits. Sizes are in frame pixels
// at full resolution, the units Motion's own text uses.
@interface TextStyle : NSObject
- (instancetype)initWithFontName:(NSString *)fontName
                            size:(CGFloat)size
                          colour:(TextColour)colour
                     lineSpacing:(CGFloat)lineSpacing
                        tracking:(CGFloat)tracking NS_DESIGNATED_INITIALIZER;
// No extra line spacing or tracking.
- (instancetype)initWithFontName:(NSString *)fontName size:(CGFloat)size colour:(TextColour)colour;
- (instancetype)init NS_UNAVAILABLE;
@property(nonatomic, readonly, copy) NSString *fontName;
@property(nonatomic, readonly) CGFloat size;
@property(nonatomic, readonly) TextColour colour;
// Space added between lines, in frame pixels; negative tightens them.
@property(nonatomic, readonly) CGFloat lineSpacing;
// Space added after each character, as a percentage of the type size.
@property(nonatomic, readonly) CGFloat tracking;
// The face for `fontName` at `size`, or the system font when no installed face
// answers to the name.
- (CTFontRef)createFont CF_RETURNS_RETAINED;
@end

// The installed face called `name`, matched as a PostScript name, a full name
// such as "Helvetica Neue Bold", or a family such as "Helvetica Neue". NULL
// when nothing matches, rather than Core Text's silent substitute.
CTFontRef _Nullable TextFontNamed(NSString *name, CGFloat size) CF_RETURNS_RETAINED;

NS_ASSUME_NONNULL_END
