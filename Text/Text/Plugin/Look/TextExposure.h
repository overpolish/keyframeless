/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextLook.h"

NS_ASSUME_NONNULL_BEGIN

// One layer's controls a template offers in the clip's Style panel: the
// layer's place in the look's stack, back to front, its title and symbol, and
// the controls its "expose" names, in the order its shader declares them.
@interface TextExposedGroup : NSObject
@property(nonatomic, readonly) NSUInteger layerIndex;
@property(nonatomic, readonly, copy) NSString *title;
@property(nonatomic, readonly, copy, nullable) NSString *symbol;
@property(nonatomic, readonly, copy) NSArray<SSParameter *> *parameters;
- (instancetype)initWithIndex:(NSUInteger)layerIndex
                        title:(NSString *)title
                       symbol:(nullable NSString *)symbol
                   parameters:(NSArray<SSParameter *> *)parameters;
@end

// The groups of `look` that offer any control, its front layer first, as the
// Creator lists layers. A name a layer's shader does not declare is passed
// over.
NSArray<TextExposedGroup *> *TextExposedGroups(TextLook *look);

NS_ASSUME_NONNULL_END
