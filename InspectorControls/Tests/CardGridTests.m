/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Cards fill rows that span the grid exactly, filter out without gaps, give
// way to an empty state when none show, and draw their picture once per size.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICCardGrid.h"
#import "ICEmptyState.h"
#import "InspectorTokens.h"

// As many columns as fit at the narrowest width, the last ending exactly at
// the width on whole points, rows a card and a gap apart.
static void testColumnsSpanTheWidth(void) {
  assert(ICCardColumnsForWidth(50).columns == 1 && ICCardColumnsForWidth(0).columns == 1);
  ICCardColumns three = ICCardColumnsForWidth(341);
  assert(three.columns == 3);
  NSRect first = ICCardFrame(0, three), last = ICCardFrame(2, three), below = ICCardFrame(3, three);
  assert(NSMinX(first) == 0 && NSMaxX(last) == 341);
  assert(NSWidth(first) >= ICInspectorCardMinimumWidth && floor(NSWidth(last)) == NSWidth(last));
  assert(NSMinX(below) == 0 && NSMinY(below) == NSHeight(first) + ICInspectorCardGap);
  assert(ICCardGridHeight(2.5) == 2.5 * (ICInspectorCardImageHeight + ICInspectorCardTitleHeight) + 2 * ICInspectorCardGap);
}

static ICCard *Card(NSString *title) {
  ICCard *card = [[ICCard alloc] initWithTitle:title];
  card.representedObject = title;
  return card;
}

static ICEmptyState *EmptyStateOf(ICCardGrid *grid) {
  for (NSView *view in grid.subviews)
    if ([view isKindOfClass:ICEmptyState.class]) return (ICEmptyState *)view;
  return nil;
}

// Filtered cards drop out and the rest close up; with none shown the empty
// state stands in, and without any cards at all it stays away.
static void testFilteringAndTheEmptyState(void) {
  ICCardGrid *grid = [[ICCardGrid alloc] initWithVisibleRows:2.5];
  grid.frame = NSMakeRect(0, 0, 341, NSHeight(grid.frame));
  ICEmptyState *empty = EmptyStateOf(grid);
  grid.cards = @[];
  assert(empty.hidden);
  grid.cards = @[ Card(@"Box"), Card(@"Shadow"), Card(@"Rise"), Card(@"Clean") ];
  assert(grid.shownCards.count == 4 && empty.hidden);
  __block NSString *wanted = @"Rise";
  grid.isShown = ^BOOL(ICCard *card) {
    return [card.title isEqualToString:wanted];
  };
  grid.emptyMessage = @"Nothing";
  [grid reload];
  assert(grid.shownCards.count == 1 && NSMinX(grid.shownCards[0].frame) == 0 && grid.cards[0].hidden);
  wanted = @"Zebra";
  [grid reload];
  assert(!grid.shownCards.count && !empty.hidden && [empty.message isEqualToString:@"Nothing"]);
}

// A card reports a pick with itself, and asks for its picture at its face's
// size once until that size changes.
static void testCardsPickAndDrawOnce(void) {
  ICCard *card = Card(@"Box");
  __block ICCard *picked = nil;
  card.onPick = ^(ICCard *which) {
    picked = which;
  };
  [card mouseDown:[NSEvent new]];
  assert(picked == card);
  // A card offers the menu it is given, and none without one; a plain click
  // still picks a card that has a menu.
  assert(![card menuForEvent:[NSEvent new]]);
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Box"];
  card.menuProvider = ^NSMenu *(ICCard *which) {
    return which == card ? menu : nil;
  };
  picked = nil;
  [card mouseDown:[NSEvent new]];
  assert([card menuForEvent:[NSEvent new]] == menu && picked == card);
  __block NSUInteger draws = 0;
  __block NSSize asked = NSZeroSize;
  card.imageProvider = ^NSImage *(NSSize points, CGFloat __unused scale) {
    ++draws;
    asked = points;
    return [[NSImage alloc] initWithSize:points];
  };
  NSBitmapImageRep *bitmap = [card bitmapImageRepForCachingDisplayInRect:card.bounds];
  [card cacheDisplayInRect:card.bounds toBitmapImageRep:bitmap];
  [card cacheDisplayInRect:card.bounds toBitmapImageRep:bitmap];
  assert(draws == 1 && NSEqualSizes(asked, card.face.size) && NSHeight(card.face) == ICInspectorCardImageHeight);
  card.frameSize = NSMakeSize(140, NSHeight(card.frame));
  [card cacheDisplayInRect:card.bounds toBitmapImageRep:[card bitmapImageRepForCachingDisplayInRect:card.bounds]];
  assert(draws == 2 && asked.width == 140);
  card.selected = YES;
  assert(card.selected);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testColumnsSpanTheWidth();
    testFilteringAndTheEmptyState();
    testCardsPickAndDrawOnce();
  }
  puts("CardGridTests: columns spanning the width, filtering and the empty state, picks and one draw per size passed");
  return 0;
}
