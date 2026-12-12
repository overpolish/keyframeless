/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <CoreGraphics/CoreGraphics.h>
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// The pen strokes of a single-line font, such as EMS Allure, read from its
// SVG form: each character a few open lines in the order a pen draws them,
// which a font's filled outlines cannot give. Text set in the TrueType font
// of the same family, built from the strokes with their spacing
// (scripts/fonts/build-stroke-font.py), is laid out as they were drawn, and
// the strokes are drawn at its glyphs' places.
@interface TextStrokeFont : NSObject
// The stroke font of `family`, nil when none is registered.
+ (nullable instancetype)strokeFontForFamily:(NSString *)family;
// The families with a stroke font registered, sorted by name.
@property(class, nonatomic, readonly) NSArray<NSString *> *families;
// Reads an SVG font; nil when it holds no glyphs.
+ (nullable instancetype)strokeFontWithData:(NSData *)data;
// The SVG font's family.
@property(nonatomic, readonly, copy, nullable) NSString *family;
@property(nonatomic, readonly) CGFloat unitsPerEm;
// The strokes of `character`, each a run of CGPoints in font units, y up from
// the baseline, in drawing order; nil for a character the font lacks.
- (nullable NSArray<NSData *> *)strokesForCharacter:(NSString *)character;
@end

// A run of CGPoints in thousandths of an em drawn as B-spline curves between
// its corners, the points where it turns back by more than a right angle,
// sampled every few thousandths. scripts/fonts/build-stroke-font.py smooths
// a stroke font's outlines the same way.
NSData *TextStrokeSmoothed(NSData *stroke);

// Registers every SVG stroke font in `directory` under its family, so text in
// that family can be drawn as strokes.
void TextRegisterStrokeFontsInDirectory(NSURL *directory);

NS_ASSUME_NONNULL_END
