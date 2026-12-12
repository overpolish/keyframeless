/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorPanel_Private.h"

@import InspectorControls;

#import "TextLookJSON.h"

@implementation TextCreatorPanel (Accent)

- (void)addArrangementRows {
  NSArray<NSString *> *names = @[ @"Lines", @"Stack", @"Staircase" ];
  ICPopUpRow *arrangement = [[ICPopUpRow alloc] initWithLabel:@"Arrangement" items:names];
  arrangement.selection = names[self.model.arrangement];
  __weak TextCreatorPanel *weakSelf = self;
  TextCreatorModel *model = self.model;
  arrangement.onChange = ^(NSString *selection) {
    NSUInteger index = [names indexOfObject:selection];
    if (index == NSNotFound) return;
    model.arrangement = (TextArrangement)index;
    [weakSelf changed];
  };
  [self add:arrangement];
  [self slider:@"Step" minimum:0 maximum:3 suffix:@"" digits:2 value:model.step
        change:^(TextCreatorModel *m, double v) { m.step = v; }];
}

// The accent sets apart the words a clip marks: in the inspector's Text row,
// a right-click accents a word when the template has an accent.
- (void)addAccentRows {
  TextCreatorModel *model = self.model;
  __weak TextCreatorPanel *weakSelf = self;
  [self switchNamed:@"Accent Words" value:model.accentOn change:^(TextCreatorModel *m, BOOL on) { m.accentOn = on; }];
  ICFontRow *font = [[ICFontRow alloc] initWithLabel:@"Font" catalog:ICFontCatalog.installed];
  font.frame = NSMakeRect(0, 0, TextCreatorPanelWidth, NSHeight(font.frame));
  font.fontName = model.accentFontName;
  font.onFontChange = ^(NSString *postScriptName) {
    model.accentFontName = postScriptName;
    [weakSelf changed];
  };
  [self add:font];
  [self slider:@"Size" minimum:0.5 maximum:3 suffix:@"×" digits:2 value:model.accentScale
        change:^(TextCreatorModel *m, double v) { m.accentScale = v; }];
  [self switchNamed:@"Own Colour" value:model.accentColoured change:^(TextCreatorModel *m, BOOL on) { m.accentColoured = on; }];
  [self colour:@"Color" value:model.accentColour change:^(TextCreatorModel *m, TextColour c) { m.accentColour = c; }];
  [self addGap];
}

// How the look follows the words as they are said. Pill, underline and word
// glow layers mark the said word too; they are added under Layers.
- (void)addWordRows {
  NSTextField *heading = ICHeadingLabel(@"Words");
  heading.frame = NSMakeRect(ICInspectorLabelInset, 0, TextCreatorPanelWidth - ICInspectorLabelInset, 20);
  [self add:heading];
  TextCreatorModel *model = self.model;
  [self switchNamed:@"Come On as Said" value:model.revealWords change:^(TextCreatorModel *m, BOOL on) { m.revealWords = on; }];
  // 0 shows every word.
  [self slider:@"Showing" minimum:0 maximum:TextWordsVisibleLimit suffix:@"" digits:0 value:model.visibleWords
        change:^(TextCreatorModel *m, double v) { m.visibleWords = (NSUInteger)lround(MAX(v, 0)); }];
  [self switchNamed:@"Said Colour" value:model.saidColoured change:^(TextCreatorModel *m, BOOL on) { m.saidColoured = on; }];
  [self colour:@"Color" value:model.saidColour change:^(TextCreatorModel *m, TextColour c) { m.saidColour = c; }];
  [self addGap];
}

@end
