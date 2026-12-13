/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "CECompletion.h"

@implementation CECompletion

- (instancetype)initWithName:(NSString *)name detail:(NSString *)detail insert:(NSString *)insert {
  if ((self = [super init])) {
    _name = [name copy];
    _detail = [detail copy];
    _insert = [insert copy];
  }
  return self;
}

@end

NSArray<CECompletion *> *CECompletionsMatching(NSArray<CECompletion *> *completions, NSString *prefix, NSUInteger limit) {
  NSMutableArray<CECompletion *> *matches = [NSMutableArray array];
  for (CECompletion *completion in completions) {
    if (matches.count == limit) break;
    NSString *name = completion.name;
    if (!prefix.length || (name.length > prefix.length &&
                           [name rangeOfString:prefix options:NSCaseInsensitiveSearch | NSAnchoredSearch].location != NSNotFound))
      [matches addObject:completion];
  }
  return matches;
}
