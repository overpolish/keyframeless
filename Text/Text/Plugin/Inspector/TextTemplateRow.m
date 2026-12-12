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

@implementation TextTemplateRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  ICFadingScrollView *_grid;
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

  NSTextField *title = [NSTextField labelWithString:@"Template"];
  title.font = ICInspectorTokens.labelFont;
  title.textColor = ICInspectorTokens.labelColor;
  title.frame = NSMakeRect(ICInspectorLabelInset, height - TextRowHeaderHeight + ICInspectorLabelY, 120,
                           ICInspectorTextHeight);
  title.autoresizingMask = NSViewMinYMargin;
  [self addSubview:title];

  NSButton *creator = [NSButton buttonWithTitle:@"Creator…" target:self action:@selector(openCreator:)];
  creator.controlSize = NSControlSizeSmall;
  creator.bezelStyle = NSBezelStyleRounded;
  creator.font = [NSFont systemFontOfSize:NSFont.smallSystemFontSize];
  [creator sizeToFit];
  creator.frame = NSMakeRect(320 - NSWidth(creator.frame) - 8, height - TextRowHeaderHeight + 1,
                             NSWidth(creator.frame), NSHeight(creator.frame));
  creator.autoresizingMask = NSViewMinXMargin | NSViewMinYMargin;
  [self addSubview:creator];

  _grid = [[ICFadingScrollView alloc] initWithFrame:NSMakeRect(ICInspectorLabelInset - 2, TextRowBottomInset / 2,
                                                               320 - ICInspectorLabelInset - 6, gridHeight)];
  _grid.autoresizingMask = NSViewWidthSizable;
  _grid.documentView = [[TextTemplateGrid alloc] initWithFrame:NSZeroRect];
  [self addSubview:_grid];
  [self rebuildTiles];
  [NSNotificationCenter.defaultCenter addObserver:self
                                         selector:@selector(libraryDidChange:)
                                             name:TextTemplateLibraryDidChangeNotification
                                           object:nil];
  return self;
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

// As many columns as the width holds, filled left to right from the top.
- (void)layOutTiles {
  CGFloat width = NSWidth(_grid.contentView.bounds);
  NSUInteger columns = MAX((NSUInteger)1, (NSUInteger)floor((width + TextRowTileGap) /
                                                            (TextTemplateTileSize.width + TextRowTileGap)));
  [_tiles enumerateObjectsUsingBlock:^(TextTemplateTile *tile, NSUInteger i, BOOL *__unused stop) {
    tile.frameOrigin = NSMakePoint((i % columns) * (TextTemplateTileSize.width + TextRowTileGap),
                                   (i / columns) * (TextTemplateTileSize.height + TextRowTileGap));
  }];
  NSUInteger rows = (_tiles.count + columns - 1) / columns;
  CGFloat height = rows ? rows * TextTemplateTileSize.height + (rows - 1) * TextRowTileGap : 0;
  _grid.documentView.frameSize = NSMakeSize(width, height);
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self layOutTiles];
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
