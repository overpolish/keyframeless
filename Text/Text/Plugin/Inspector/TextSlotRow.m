/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextSlotRow.h"

@implementation TextSlotRow

- (instancetype)initWithFrame:(NSRect)frame {
  return [super initWithFrame:NSMakeRect(NSMinX(frame), NSMinY(frame), NSWidth(frame), 0)];
}

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, 0);
}

@end
