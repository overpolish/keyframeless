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
// A badge draws white on a dark disc in the face's top-right corner, and the
// rest of the face stays as it was.
static void testBadgesMarkTheCorner(void) {
  ICCard *card = Card(@"Mine");
  NSColor *(^pixel)(NSPoint) = ^NSColor *(NSPoint point) {
    NSBitmapImageRep *bitmap = [card bitmapImageRepForCachingDisplayInRect:card.bounds];
    [card cacheDisplayInRect:card.bounds toBitmapImageRep:bitmap];
    CGFloat scale = bitmap.pixelsWide / NSWidth(card.bounds);
    return [[bitmap colorAtX:(NSInteger)(point.x * scale) y:(NSInteger)((NSHeight(card.bounds) - point.y) * scale)]
        colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
  };
  NSRect face = card.face;
  NSPoint corner = NSMakePoint(NSMaxX(face) - 5 - 9, NSMaxY(face) - 5 - 3), middle = NSMakePoint(NSMidX(face), NSMidY(face));
  NSColor *plainCorner = pixel(corner), *plainMiddle = pixel(middle);
  card.badgeSymbolName = @"person.fill";
  NSColor *badgedCorner = pixel(corner), *badgedMiddle = pixel(middle);
  assert(fabs(badgedCorner.redComponent - plainCorner.redComponent) > 0.05);
  assert(fabs(badgedMiddle.redComponent - plainMiddle.redComponent) < 0.01);
}

// Resting the pointer on a card plays its moving picture from the start, and
// leaving it shows the still picture again; a card that cannot move stays
// still.
static void testCardsPlayWhileHovered(void) {
  ICCard *card = Card(@"Rise");
  [card mouseEntered:[NSEvent new]];
  assert(!card.playing);
  __block double asked = -1;
  card.movingImageProvider = ^NSImage *(NSSize points, CGFloat __unused scale, double seconds) {
    asked = seconds;
    return [[NSImage alloc] initWithSize:points];
  };
  [card mouseEntered:[NSEvent new]];
  assert(card.playing && asked >= 0 && asked < 0.1);
  [card mouseExited:[NSEvent new]];
  assert(!card.playing);
}

// Scrolling the grid stops a playing card, as the card moves from under the
// pointer without being told it left.
static void testScrollingStopsPlayingCards(void) {
  ICCardGrid *grid = [[ICCardGrid alloc] initWithVisibleRows:1];
  grid.frame = NSMakeRect(0, 0, 300, ICCardGridHeight(1));
  NSMutableArray<ICCard *> *cards = [NSMutableArray array];
  for (NSString *title in @[ @"A", @"B", @"C", @"D", @"E", @"F", @"G", @"H" ]) {
    ICCard *card = Card(title);
    card.movingImageProvider = ^NSImage *(NSSize points, CGFloat __unused scale, double __unused seconds) {
      return [[NSImage alloc] initWithSize:points];
    };
    [cards addObject:card];
  }
  grid.cards = cards;
  [grid layoutSubtreeIfNeeded];
  [cards.firstObject mouseEntered:[NSEvent new]];
  assert(cards.firstObject.playing);
  NSScrollView *scroll = (NSScrollView *)grid.subviews.firstObject;
  [scroll.contentView scrollToPoint:NSMakePoint(0, 40)];
  assert(!cards.firstObject.playing);
}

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
    testBadgesMarkTheCorner();
    testCardsPlayWhileHovered();
    testScrollingStopsPlayingCards();
  }
  puts("CardGridTests: columns spanning the width, filtering and the empty state, picks and one draw per size, badges, hover playback passed");
  return 0;
}
