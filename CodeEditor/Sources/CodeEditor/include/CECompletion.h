/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// One thing the editor offers to complete the word at the caret: its name,
// which the typed word is matched against; a short detail shown beside it
// (a signature or what it is); and the text accepting it inserts in place of
// the word.
@interface CECompletion : NSObject
- (instancetype)initWithName:(NSString *)name detail:(NSString *)detail insert:(NSString *)insert;
@property(nonatomic, readonly, copy) NSString *name, *detail, *insert;
@end

// The completions whose names start with `prefix`, ignoring case, exact
// matches dropped, at most `limit` of them in their given order; every one
// for an empty prefix.
NSArray<CECompletion *> *CECompletionsMatching(NSArray<CECompletion *> *completions, NSString *prefix, NSUInteger limit);

NS_ASSUME_NONNULL_END
