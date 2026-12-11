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

@implementation TextTemplateRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  NSScrollView *_strip;
  NSArray<TextTemplateTile *> *_tiles;
  NSInteger _selectedNumber;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  CGFloat height = TextRowHeaderHeight + TextTemplateTileSize.height + TextRowBottomInset;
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

  _strip = [[NSScrollView alloc] initWithFrame:NSMakeRect(ICInspectorLabelInset - 2, TextRowBottomInset / 2,
                                                          320 - ICInspectorLabelInset - 6,
                                                          TextTemplateTileSize.height)];
  _strip.autoresizingMask = NSViewWidthSizable;
  _strip.drawsBackground = NO;
  _strip.hasHorizontalScroller = YES;
  _strip.autohidesScrollers = YES;
  _strip.scrollerStyle = NSScrollerStyleOverlay;
  [self addSubview:_strip];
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
  NSMutableArray<TextTemplateTile *> *tiles = [NSMutableArray array];
  NSView *content = [[NSView alloc] initWithFrame:NSZeroRect];
  CGFloat x = 0;
  __weak TextTemplateRow *weakSelf = self;
  for (TextTemplate *textTemplate in [TextTemplateLibrary shared].templates) {
    TextTemplateTile *tile = [[TextTemplateTile alloc] initWithTemplate:textTemplate];
    tile.frameOrigin = NSMakePoint(x, 0);
    tile.selected = textTemplate.number == _selectedNumber;
    tile.onPick = ^(TextTemplate *picked) {
      [weakSelf applyTemplate:picked];
    };
    [content addSubview:tile];
    [tiles addObject:tile];
    x += TextTemplateTileSize.width + TextRowTileGap;
  }
  content.frame = NSMakeRect(0, 0, MAX(x - TextRowTileGap, 0), TextTemplateTileSize.height);
  _strip.documentView = content;
  _tiles = tiles;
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
