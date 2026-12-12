/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplateRow.h"

@import InspectorControls;

#import "TextParameters.h"
#import "TextTemplateTile.h"
#import "TextTemplateWrite.h"

static const CGFloat TextRowHeaderHeight = ICInspectorRowHeight, TextRowTileGap = 6, TextRowBottomInset = 8;

// The host sizes an inspector view once, so the gallery's height is fixed:
// two and a half rows of tiles, the half row showing there is more to scroll.
static const CGFloat TextRowVisibleRows = 2.5;

// Tiles fill rows from the top, so the grid is flipped.
@interface TextTemplateGrid : NSView
@end
@implementation TextTemplateGrid
- (BOOL)isFlipped {
  return YES;
}
@end

@interface TextTemplateRow () <NSSearchFieldDelegate>
@end

@implementation TextTemplateRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  ICFadingScrollView *_grid;
  ICSearchField *_search;
  NSStackView *_noResults;
  NSTextField *_noResultsLabel;
  NSArray<TextTemplateTile *> *_tiles;
  NSInteger _selectedNumber;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  CGFloat gridHeight = TextRowVisibleRows * TextTemplateTileSize.height + floor(TextRowVisibleRows) * TextRowTileGap;
  CGFloat height = TextRowHeaderHeight + gridHeight + TextRowBottomInset;
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, height)])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.autoresizingMask = NSViewWidthSizable;

  // The header's label, search and button share its line's middle, where the
  // inspector's own rows centre their labels.
  CGFloat middle = height - TextRowHeaderHeight + ICInspectorLabelY + ICInspectorTextHeight / 2;
  NSTextField *title = [NSTextField labelWithString:@"Template"];
  title.font = ICInspectorTokens.labelFont;
  title.textColor = ICInspectorTokens.labelColor;
  [title sizeToFit];
  title.frame = NSMakeRect(ICInspectorLabelInset, round(middle - NSHeight(title.frame) / 2), NSWidth(title.frame),
                           NSHeight(title.frame));
  title.autoresizingMask = NSViewMinYMargin;
  [self addSubview:title];

  NSButton *creator = [NSButton buttonWithTitle:@"Creator…" target:self action:@selector(openCreator:)];
  creator.controlSize = NSControlSizeSmall;
  creator.bezelStyle = NSBezelStyleRounded;
  creator.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
  [creator sizeToFit];
  creator.frame = NSMakeRect(320 - NSWidth(creator.frame) - 8, round(middle - NSHeight(creator.frame) / 2),
                             NSWidth(creator.frame), NSHeight(creator.frame));
  creator.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin;
  [self addSubview:creator];

  // The search shares the header line, between the label and the button, so
  // the row's height stays what the host was first told.
  CGFloat searchX = NSMaxX(title.frame) + 10;
  _search = [[ICSearchField alloc] initWithFrame:NSZeroRect];
  [_search sizeToFit];
  _search.frame = NSMakeRect(searchX, round(middle - NSHeight(_search.frame) / 2), NSMinX(creator.frame) - 8 - searchX,
                             NSHeight(_search.frame));
  _search.placeholderString = @"Search";
  _search.delegate = self;
  _search.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
  [self addSubview:_search];

  // The grid runs to the button's right edge, its tiles widening to fill it.
  _grid = [[ICFadingScrollView alloc] initWithFrame:NSMakeRect(ICInspectorLabelInset, TextRowBottomInset / 2,
                                                               NSMaxX(creator.frame) - ICInspectorLabelInset, gridHeight)];
  _grid.autoresizingMask = NSViewWidthSizable;
  _grid.documentView = [[TextTemplateGrid alloc] initWithFrame:NSZeroRect];
  [self addSubview:_grid];
  [self addNoResultsOver:_grid.frame];
  [self rebuildTiles];
  [NSNotificationCenter.defaultCenter addObserver:self
                                         selector:@selector(libraryDidChange:)
                                             name:TextTemplateLibraryDidChangeNotification
                                           object:nil];
  return self;
}

// Shown in the grid's place when a search matches nothing.
- (void)addNoResultsOver:(NSRect)frame {
  NSImageSymbolConfiguration *size = [NSImageSymbolConfiguration configurationWithPointSize:18
                                                                                     weight:NSFontWeightRegular];
  NSImageView *icon = [NSImageView imageViewWithImage:[[NSImage imageWithSystemSymbolName:@"magnifyingglass"
                                                                 accessibilityDescription:nil]
                                                          imageWithSymbolConfiguration:size]];
  icon.contentTintColor = ICInspectorTokens.labelColor;
  _noResultsLabel = [NSTextField labelWithString:@""];
  _noResultsLabel.font = ICInspectorTokens.labelFont;
  _noResultsLabel.textColor = ICInspectorTokens.labelColor;
  _noResultsLabel.alignment = NSTextAlignmentCenter;
  _noResultsLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
  _noResults = [[NSStackView alloc] initWithFrame:frame];
  _noResults.orientation = NSUserInterfaceLayoutOrientationVertical;
  [_noResults setViews:@[ icon, _noResultsLabel ] inGravity:NSStackViewGravityCenter];
  _noResults.spacing = 6;
  _noResults.alignment = NSLayoutAttributeCenterX;
  _noResults.frame = frame;
  _noResults.autoresizingMask = NSViewWidthSizable;
  _noResults.hidden = YES;
  [self addSubview:_noResults];
}

- (void)dealloc {
  [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (void)rebuildTiles {
  for (TextTemplateTile *tile in _tiles) [tile removeFromSuperview];
  NSMutableArray<TextTemplateTile *> *tiles = [NSMutableArray array];
  __weak TextTemplateRow *weakSelf = self;
  for (TextTemplate *textTemplate in [TextTemplateLibrary shared].templates) {
    TextTemplateTile *tile = [[TextTemplateTile alloc] initWithTemplate:textTemplate];
    tile.selected = textTemplate.number == _selectedNumber;
    tile.onPick = ^(TextTemplate *picked) {
      [weakSelf applyTemplate:picked];
    };
    [_grid.documentView addSubview:tile];
    [tiles addObject:tile];
  }
  _tiles = tiles;
  [self layOutTiles];
}

// The tiles that match the search, as many to a row as fit at their
// narrowest, widened so each row spans the grid, filled from the top. Column
// edges are rounded one by one, so the last column ends exactly at the
// grid's edge on whole points.
- (void)layOutTiles {
  CGFloat width = NSWidth(_grid.contentView.bounds);
  NSUInteger columns = MAX((NSUInteger)1, (NSUInteger)floor((width + TextRowTileGap) /
                                                            (TextTemplateTileSize.width + TextRowTileGap)));
  CGFloat pitch = (width + TextRowTileGap) / columns;
  NSString *query = _search.stringValue ?: @"";
  NSUInteger shown = 0;
  for (TextTemplateTile *tile in _tiles) {
    tile.hidden = !TextTemplateMatches(tile.textTemplate, query);
    if (tile.hidden) continue;
    NSUInteger column = shown % columns;
    CGFloat left = round(column * pitch), right = round((column + 1) * pitch) - TextRowTileGap;
    tile.frame = NSMakeRect(left, (shown / columns) * (TextTemplateTileSize.height + TextRowTileGap), right - left,
                            TextTemplateTileSize.height);
    ++shown;
  }
  _noResults.hidden = shown > 0 || !_tiles.count;
  NSString *shownQuery = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  _noResultsLabel.stringValue = [NSString stringWithFormat:@"No templates match “%@”", shownQuery];
  NSUInteger rows = (shown + columns - 1) / columns;
  CGFloat height = rows ? rows * TextTemplateTileSize.height + (rows - 1) * TextRowTileGap : 0;
  _grid.documentView.frameSize = NSMakeSize(width, height);
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self layOutTiles];
}

- (void)controlTextDidChange:(NSNotification *)notification {
  [self layOutTiles];
  [_grid.contentView scrollToPoint:NSZeroPoint];
  [_grid reflectScrolledClipView:_grid.contentView];
}

- (void)libraryDidChange:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self rebuildTiles];
  });
}

// Registered only while on screen: the host keeps views it is not showing.
- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (self.window) {
    [_clock addView:self];
    [_clock refreshNow];
  } else {
    [_clock removeView:self];
  }
}

- (void)refreshInspectorValuesInAction:(id<FxCustomParameterActionAPI_v4>)action {
  id<FxParameterRetrievalAPI_v6> get = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  int number = 0;
  if (![get getIntValue:&number fromParameter:TextParameterTemplate atTime:action.currentTime]) return;
  _selectedNumber = number;
  for (TextTemplateTile *tile in _tiles) tile.selected = tile.textTemplate.number == number;
}

- (NSView *)inspectorRefreshView {
  return self;
}

- (void)applyTemplate:(TextTemplate *)textTemplate {
  id<PROAPIAccessing> manager = _apiManager;
  if (manager)
    KFHostEdit(manager, self, @"Apply Template", ^BOOL(CMTime time) {
      return TextWriteTemplate(textTemplate, manager, time);
    });
  [_clock refreshNow];
}

- (void)openCreator:(id)sender {
  if (self.onOpenCreator) self.onOpenCreator();
}

@end
