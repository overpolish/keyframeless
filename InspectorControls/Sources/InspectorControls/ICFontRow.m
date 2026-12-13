/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#import "ICFontRow.h"

#import "ICInspectorRow.h"
#import "InspectorTokens.h"

// The family menu lists every installed family, each drawn in its own face,
// which loads every family's font. It is filled only when it opens; until
// then it holds the current family alone, which is all the closed pop-up
// shows.
@interface ICFontRow () <NSMenuDelegate>
@end

static const CGFloat ICFontMenuGap = 8;

@implementation ICFontRow

- (instancetype)initWithLabel:(NSString *)label catalog:(ICFontCatalog *)catalog {
  if (!(self = [super initWithFrame:NSMakeRect(0, 0, 320, ICInspectorRowHeight)])) return nil;
  _catalog = catalog;
  self.autoresizingMask = NSViewWidthSizable;
  _titleLabel = [ICMenuTextField labelWithString:label];
  _titleLabel.font = ICInspectorTokens.labelFont;
  _titleLabel.textColor = ICInspectorTokens.labelColor;
  [self addSubview:_titleLabel];
  _familyMenu = [[ICPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
  _familyMenu.menu.delegate = self;
  _familyMenu.target = self;
  _familyMenu.action = @selector(familyChosen:);
  _familyMenu.accessibilityLabel = [label stringByAppendingString:@" family"];
  _styleMenu = [[ICPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO];
  _styleMenu.target = self;
  _styleMenu.action = @selector(styleChosen:);
  _styleMenu.accessibilityLabel = [label stringByAppendingString:@" style"];
  [self addSubview:_familyMenu];
  [self addSubview:_styleMenu];
  _enabled = YES;
  [self showFont];
  return self;
}

#pragma mark - Value

- (void)setCatalog:(ICFontCatalog *)catalog {
  if (catalog == _catalog) return;
  _catalog = catalog;
  [self showFont];
}

- (void)setFontName:(NSString *)fontName {
  if (fontName == _fontName || [fontName isEqualToString:_fontName]) return;
  _fontName = [fontName copy];
  [self showFont];
}

- (BOOL)interacting {
  return self.familyMenu.interacting || self.styleMenu.interacting;
}

- (void)setEnabled:(BOOL)enabled {
  _enabled = enabled;
  self.familyMenu.enabled = enabled;
  self.styleMenu.enabled = enabled && [self.catalog faceNamed:self.fontName ?: @""] != nil;
  self.titleLabel.textColor = enabled ? ICInspectorTokens.labelColor : ICInspectorTokens.disabledTextColor;
}

static NSMenuItem *ICFontItem(NSString *title, NSString *_Nullable postScriptName, id _Nullable represented) {
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:NULL keyEquivalent:@""];
  item.representedObject = represented;
  NSFont *font = postScriptName ? [NSFont fontWithName:postScriptName size:NSFont.systemFontSize] : nil;
  if (font) item.attributedTitle = [[NSAttributedString alloc] initWithString:title attributes:@{NSFontAttributeName : font}];
  return item;
}

// The face a family's menu item is drawn in: its regular face.
- (NSString *)sampleFaceOfFamily:(NSString *)family {
  return [self.catalog faceInFamily:family matching:nil].postScriptName;
}

- (void)showFont {
  ICFontFace *face = self.fontName ? [self.catalog faceNamed:self.fontName] : nil;
  [self.familyMenu removeAllItems];
  [self.styleMenu removeAllItems];
  if (face) {
    [self.familyMenu.menu addItem:ICFontItem(face.familyName, [self sampleFaceOfFamily:face.familyName], face.familyName)];
    for (ICFontFace *member in [self.catalog facesOfFamily:face.familyName])
      [self.styleMenu.menu addItem:ICFontItem(member.styleName, member.postScriptName, member)];
    [self.styleMenu selectItemAtIndex:[[self.catalog facesOfFamily:face.familyName] indexOfObject:face]];
  } else if (self.fontName.length) {
    // Keep the stored name visible: the face may be installed on the Mac the
    // project came from, and picking anything here would replace it.
    [self.familyMenu.menu addItem:ICFontItem(self.fontName, nil, nil)];
    [self.styleMenu.menu addItem:ICFontItem(@"Missing", nil, nil)];
  }
  [self.familyMenu selectItemAtIndex:self.familyMenu.numberOfItems ? 0 : -1];
  self.styleMenu.enabled = self.enabled && face != nil;
  self.needsDisplay = YES;
}

- (void)menuNeedsUpdate:(NSMenu *)menu {
  if (menu != self.familyMenu.menu) return;
  NSString *current = [self.catalog faceNamed:self.fontName ?: @""].familyName;
  [menu removeAllItems];
  for (NSString *family in self.catalog.familyNames)
    [menu addItem:ICFontItem(family, [self sampleFaceOfFamily:family], family)];
  NSInteger index = current ? [self.catalog.familyNames indexOfObject:current] : NSNotFound;
  if (index != NSNotFound) [self.familyMenu selectItemAtIndex:index];
}

#pragma mark - Choices

- (void)choose:(ICFontFace *)face {
  if (!face) {
    [self showFont];
    return;
  }
  BOOL changed = ![face.postScriptName isEqualToString:self.fontName];
  self.fontName = face.postScriptName;
  [self showFont];
  if (changed && self.onFontChange) self.onFontChange(face.postScriptName);
}

- (void)familyChosen:(NSPopUpButton *)sender {
  NSString *family = sender.selectedItem.representedObject;
  ICFontFace *current = [self.catalog faceNamed:self.fontName ?: @""];
  [self choose:family ? [self.catalog faceInFamily:family matching:current] : nil];
}

- (void)styleChosen:(NSPopUpButton *)sender {
  id face = sender.selectedItem.representedObject;
  [self choose:[face isKindOfClass:ICFontFace.class] ? face : nil];
}

#pragma mark - Layout

- (NSSize)intrinsicContentSize {
  return NSMakeSize(NSViewNoIntrinsicMetric, ICInspectorRowHeight);
}

// The same columns as ICInspectorRow: the label column, then the menus, the
// face's chevron ending on the inspector's value edge as the host's values do.
- (void)layout {
  [super layout];
  CGFloat width = NSWidth(self.bounds);
  CGFloat labelWidth = ICInspectorLabelColumnWidth(width, 140);
  CGFloat contentEnd = MAX(labelWidth, ICInspectorValueEdge(width) + ICPopUpChevronEndInset);
  self.titleLabel.frame =
      NSMakeRect(ICInspectorLabelInset, ICInspectorLabelY, MAX(0, labelWidth - 27), ICInspectorTextHeight);
  CGFloat available = MAX(0, contentEnd - labelWidth - ICFontMenuGap);
  CGFloat familyWidth = floor(available * 0.6);
  CGFloat y = ICInspectorLabelY - ICInspectorValueDrop;
  self.familyMenu.frame = NSMakeRect(labelWidth, y, familyWidth, ICInspectorTextHeight);
  self.styleMenu.frame = NSMakeRect(labelWidth + familyWidth + ICFontMenuGap, y, available - familyWidth,
                                    ICInspectorTextHeight);
}

@end
