/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICCardGrid.h"

#import "ICEmptyState.h"
#import "ICFadingScrollView.h"
#import "InspectorTokens.h"

static const CGFloat ICCardHeight = ICInspectorCardImageHeight + ICInspectorCardTitleHeight;

ICCardColumns ICCardColumnsForWidth(CGFloat width) {
  NSUInteger columns = MAX((NSUInteger)1, (NSUInteger)floor((width + ICInspectorCardGap) /
                                                            (ICInspectorCardMinimumWidth + ICInspectorCardGap)));
  return (ICCardColumns){columns, (MAX(width, 0) + ICInspectorCardGap) / columns};
}

NSRect ICCardFrame(NSUInteger index, ICCardColumns columns) {
  NSUInteger column = index % columns.columns, row = index / columns.columns;
  CGFloat left = round(column * columns.pitch), right = round((column + 1) * columns.pitch) - ICInspectorCardGap;
  return NSMakeRect(left, row * (ICCardHeight + ICInspectorCardGap), MAX(right - left, 0), ICCardHeight);
}

CGFloat ICCardGridHeight(CGFloat rows) {
  return rows * ICCardHeight + floor(rows) * ICInspectorCardGap;
}

// Cards fill rows from the top, so the grid is flipped.
@interface ICCardGridContent : NSView
@end
@implementation ICCardGridContent
- (BOOL)isFlipped {
  return YES;
}
@end

@implementation ICCardGrid {
  ICFadingScrollView *_scroll;
  ICEmptyState *_empty;
  // Where in the window the last scroll over this grid's window happened.
  // Smooth scrolling moves the content after the scroll event has gone, so
  // the place is kept as each event passes.
  id _scrollMonitor;
  NSPoint _scrollPointer;
  BOOL _knowsScrollPointer;
}

- (instancetype)initWithVisibleRows:(CGFloat)rows {
  NSRect frame = NSMakeRect(0, 0, 300, ICCardGridHeight(rows));
  if (!(self = [super initWithFrame:frame])) return nil;
  _cards = @[];
  _shownCards = @[];
  _emptyMessage = @"";
  _scroll = [[ICFadingScrollView alloc] initWithFrame:self.bounds];
  _scroll.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
  _scroll.documentView = [[ICCardGridContent alloc] initWithFrame:NSZeroRect];
  [self addSubview:_scroll];
  _scroll.contentView.postsBoundsChangedNotifications = YES;
  [NSNotificationCenter.defaultCenter addObserver:self
                                         selector:@selector(contentScrolled:)
                                             name:NSViewBoundsDidChangeNotification
                                           object:_scroll.contentView];
  _empty = [[ICEmptyState alloc] initWithSymbolName:@"magnifyingglass"];
  _empty.frame = self.bounds;
  _empty.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
  _empty.hidden = YES;
  [self addSubview:_empty];
  return self;
}

- (void)setCards:(NSArray<ICCard *> *)cards {
  for (ICCard *card in _cards) [card removeFromSuperview];
  _cards = [cards copy];
  for (ICCard *card in _cards) [_scroll.documentView addSubview:card];
  [self reload];
}

- (void)setEmptyMessage:(NSString *)emptyMessage {
  _emptyMessage = [emptyMessage copy];
  _empty.message = _emptyMessage;
}

- (void)reload {
  [self layOutCards];
  [_scroll.contentView scrollToPoint:NSZeroPoint];
  [_scroll reflectScrolledClipView:_scroll.contentView];
}

- (void)layOutCards {
  CGFloat width = NSWidth(_scroll.contentView.bounds);
  ICCardColumns columns = ICCardColumnsForWidth(width);
  NSMutableArray<ICCard *> *shown = [NSMutableArray array];
  for (ICCard *card in _cards) {
    card.hidden = self.isShown && !self.isShown(card);
    if (card.hidden) continue;
    card.frame = ICCardFrame(shown.count, columns);
    [shown addObject:card];
  }
  _shownCards = shown;
  _empty.hidden = shown.count > 0 || !_cards.count;
  NSUInteger rows = (shown.count + columns.columns - 1) / columns.columns;
  CGFloat height = rows ? rows * ICCardHeight + (rows - 1) * ICInspectorCardGap : 0;
  _scroll.documentView.frameSize = NSMakeSize(width, height);
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self layOutCards];
}

- (void)dealloc {
  [NSNotificationCenter.defaultCenter removeObserver:self];
  if (_scrollMonitor) [NSEvent removeMonitor:_scrollMonitor];
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (_scrollMonitor) [NSEvent removeMonitor:_scrollMonitor];
  _scrollMonitor = nil;
  _knowsScrollPointer = NO;
  if (!self.window) return;
  __weak ICCardGrid *weakSelf = self;
  _scrollMonitor = [NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskScrollWheel
                                                         handler:^NSEvent *(NSEvent *event) {
                                                           ICCardGrid *grid = weakSelf;
                                                           if (grid && event.window == grid.window) {
                                                             grid->_scrollPointer = event.locationInWindow;
                                                             grid->_knowsScrollPointer = YES;
                                                           }
                                                           return event;
                                                         }];
}

// Scrolling moves cards out from under a still pointer, and the system tells
// a card the pointer left only once the pointer itself moves. So a playing
// card stops when the grid scrolls, unless the scroll happened with the
// pointer still over it.
- (void)contentScrolled:(NSNotification *)notification {
  BOOL located = _knowsScrollPointer && self.window;
  NSPoint pointer = located ? [_scroll.documentView convertPoint:_scrollPointer fromView:nil] : NSZeroPoint;
  for (ICCard *card in _cards)
    if (card.playing && !(located && NSPointInRect(pointer, card.frame))) [card stopPlaying];
}

@end
