/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#pragma once
#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// One option of an icon choice: an SF Symbol, and the words VoiceOver reads
// and the tooltip shows.
@interface ICChoice : NSObject
- (instancetype)initWithSymbolName:(NSString *)symbolName label:(NSString *)label;
@property(nonatomic, readonly, copy) NSString *symbolName;
@property(nonatomic, readonly, copy) NSString *label;
@end

// An inspector row of icon buttons in groups, one option chosen per group,
// as Final Cut Pro's text inspector shows alignment, with the chosen one in
// the host's accent. The row shows and reports choices; reading and writing
// them stays with the plugin.
@interface ICChoiceRow : NSView
- (instancetype)initWithLabel:(NSString *)label groups:(NSArray<NSArray<ICChoice *> *> *)groups;
@property(nonatomic, readonly) NSTextField *titleLabel;
@property(nonatomic, readonly, copy) NSArray<NSSegmentedControl *> *groups;
@property(nonatomic, getter=isEnabled) BOOL enabled;
- (NSInteger)selectedIndexInGroup:(NSUInteger)group;
// Shows a choice without reporting it, as a refresh from the host does. An
// index outside the group selects nothing.
- (void)selectIndex:(NSInteger)index inGroup:(NSUInteger)group;
// Called when the user picks an option, with its group and index.
@property(nonatomic, copy, nullable) void (^onChoice)(NSUInteger group, NSInteger index);
@end

NS_ASSUME_NONNULL_END
