/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplateRow.h"

@import InspectorControls;

#import "TextParameters.h"
#import "TextPreview.h"
#import "TextTemplateWrite.h"

// The host sizes an inspector view once, so the gallery's height is fixed:
// two and a half rows of cards, the half row showing there is more to scroll.
static const CGFloat TextRowVisibleRows = 3.5, TextRowBottomInset = 8;

// A card's picture shows a sample set at this size, zoomed until it fills this
// share of the card, so a short word and a stacked line both show whole.
static const CGFloat TextCardTypeSize = 150, TextCardFill = 0.8;
// Templates with an accent show it on the second word; a staircase needs two
// lines to show its step; a template marking the said word needs a word
// beside the first, which a still card shows as said.
static NSString *const TextCardSample = @"Title", *const TextCardAccentSample = @"Big *Title*",
                       *const TextCardStairsSample = @"Big\n*Title*", *const TextCardSpeechSample = @"Said Word";

@interface TextTemplateRow () <NSSearchFieldDelegate>
@end

static NSString *TextCardSampleFor(TextLook *look) {
  return look.arrangement == TextArrangementStaircase ? TextCardStairsSample
         : look.accent                                ? TextCardAccentSample
         : look.followsSpeech                         ? TextCardSpeechSample
                                                      : TextCardSample;
}

// A card's picture: its sample in the template's style at `timing`, zoomed on
// the still text so playing the motion never changes the zoom.
static NSImage *TextCardPicture(TextTemplate *textTemplate, NSSize points, CGFloat scale, TextTiming timing) {
  CGSize frame;
  TextState *still = TextPreviewFitted(TextPreviewState(textTemplate, TextCardSampleFor(textTemplate.look), TextCardTypeSize),
                                       points, TextCardFill, &frame);
  CGImageRef image = TextPreviewCreateImage(TextPreviewAtTiming(still, timing), frame,
                                            CGSizeMake(points.width * scale, points.height * scale));
  if (!image) return nil;
  NSImage *picture = [[NSImage alloc] initWithCGImage:image size:points];
  CGImageRelease(image);
  return picture;
}

@implementation TextTemplateRow {
  __weak id<PROAPIAccessing> _apiManager;
  __weak KFInspectorClock *_clock;
  ICSearchField *_search;
  ICCardGrid *_grid;
  NSInteger _selectedNumber;
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager clock:(KFInspectorClock *)clock {
  CGFloat gridHeight = ICCardGridHeight(TextRowVisibleRows);
  CGFloat height = ICInspectorRowHeight + gridHeight + TextRowBottomInset;
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, height)])) return nil;
  _apiManager = apiManager;
  _clock = clock;
  self.autoresizingMask = NSViewWidthSizable;

  _search = [[ICSearchField alloc] initWithFrame:NSZeroRect];
  [_search sizeToFit];
  _search.placeholderString = @"Search";
  _search.delegate = self;
  NSButton *creator = [ICTitleBar buttonWithTitle:@"Creator…" target:self action:@selector(openCreator:)];
  ICTitleBar *bar = [[ICTitleBar alloc] initWithTitle:@"Template" accessory:_search button:creator];
  bar.frame = NSMakeRect(0, height - ICInspectorRowHeight, 320, ICInspectorRowHeight);
  bar.autoresizingMask = NSViewWidthSizable | NSViewMinYMargin;
  [self addSubview:bar];

  // The grid runs from the label inset to the button's right edge.
  _grid = [[ICCardGrid alloc] initWithVisibleRows:TextRowVisibleRows];
  _grid.frame = NSMakeRect(ICInspectorLabelInset, TextRowBottomInset / 2,
                           320 - ICInspectorLabelInset - ICInspectorTrailingInset, gridHeight);
  _grid.autoresizingMask = NSViewWidthSizable;
  __weak ICSearchField *search = _search;
  _grid.isShown = ^BOOL(ICCard *card) {
    return TextTemplateMatches(card.representedObject, search.stringValue ?: @"");
  };
  [self addSubview:_grid];
  [[TextTemplateLibrary shared] watchSavedTemplates];
  [self rebuildCards];
  [NSNotificationCenter.defaultCenter addObserver:self
                                         selector:@selector(libraryDidChange:)
                                             name:TextTemplateLibraryDidChangeNotification
                                           object:nil];
  return self;
}

- (void)dealloc {
  [NSNotificationCenter.defaultCenter removeObserver:self];
}

// Each card shows a sample word in its template's style, drawn by the
// render's own masks, so it shows what applying the template gives.
- (ICCard *)cardForTemplate:(TextTemplate *)textTemplate {
  ICCard *card = [[ICCard alloc] initWithTitle:textTemplate.name];
  card.representedObject = textTemplate;
  card.toolTip = textTemplate.summary.length ? textTemplate.summary : textTemplate.name;
  card.selected = textTemplate.number == _selectedNumber;
  card.imageProvider = ^NSImage *(NSSize points, CGFloat scale) {
    return TextCardPicture(textTemplate, points, scale, TextTimingStill);
  };
  // Resting the pointer on a card plays the template's motion on its sample.
  card.movingImageProvider = ^NSImage *(NSSize points, CGFloat scale, double seconds) {
    return TextCardPicture(textTemplate, points, scale,
                           TextPreviewLoopTiming(textTemplate.look, TextCardSampleFor(textTemplate.look), seconds));
  };
  __weak TextTemplateRow *weakSelf = self;
  card.onPick = ^(ICCard *picked) {
    [weakSelf applyTemplate:picked.representedObject];
  };
  if ([[TextTemplateLibrary shared] canDeleteTemplate:textTemplate]) {
    card.badgeSymbolName = @"person.fill";
    card.menuProvider = ^NSMenu *(ICCard *__unused shown) {
      return [weakSelf menuForTemplate:textTemplate];
    };
  }
  return card;
}

// A saved template's menu. Delete moves its file to the Trash, and the
// library's notification redraws every gallery.
- (NSMenu *)menuForTemplate:(TextTemplate *)textTemplate {
  ICContextMenu *menu = [[ICContextMenu alloc] initWithTitle:textTemplate.name];
  NSString *title = [NSString stringWithFormat:@"Delete “%@”", textTemplate.name];
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:@selector(deleteFromMenu:) keyEquivalent:@""];
  item.target = self;
  item.representedObject = textTemplate;
  [menu addItem:item];
  return menu;
}

// Context menu items arrive while the menu still tracks, so the delete waits
// for the run loop, as host work from a context menu must (docs/host/inspector.md).
- (void)deleteFromMenu:(NSMenuItem *)item {
  TextTemplate *textTemplate = item.representedObject;
  dispatch_async(dispatch_get_main_queue(), ^{
    [[TextTemplateLibrary shared] deleteTemplate:textTemplate error:NULL];
  });
}

- (void)rebuildCards {
  NSMutableArray<ICCard *> *cards = [NSMutableArray array];
  for (TextTemplate *textTemplate in [TextTemplateLibrary shared].templates)
    [cards addObject:[self cardForTemplate:textTemplate]];
  _grid.cards = cards;
}

- (void)controlTextDidChange:(NSNotification *)notification {
  NSString *query = [_search.stringValue stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
  _grid.emptyMessage = [NSString stringWithFormat:@"No templates match “%@”", query];
  [_grid reload];
}

- (void)libraryDidChange:(NSNotification *)notification {
  dispatch_async(dispatch_get_main_queue(), ^{
    [self rebuildCards];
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
  for (ICCard *card in _grid.cards) card.selected = [card.representedObject number] == number;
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
