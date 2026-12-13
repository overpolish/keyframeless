/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "CEEditorView_Private.h"

@implementation CEEditorView (Strip)

- (NSArray<NSButton *> *)exportButtons {
  return [_exports copy];
}

- (void)setExportTitles:(NSArray<NSString *> *)exportTitles {
  _exportTitles = [exportTitles copy];
  for (NSButton *button in _exports) [button removeFromSuperview];
  [_exports removeAllObjects];
  for (NSString *title in _exportTitles) [_exports addObject:[self stripButtonTitled:title action:@selector(exportClicked:)]];
  [self layOut];
}

// A small button in the tab strip, kept under the completion list.
- (NSButton *)stripButtonTitled:(NSString *)title action:(SEL)action {
  NSButton *button = [NSButton buttonWithTitle:title target:self action:action];
  button.bezelStyle = NSBezelStyleAccessoryBarAction;
  button.controlSize = NSControlSizeSmall;
  button.font = [NSFont systemFontOfSize:11];
  if (_list) [self addSubview:button positioned:NSWindowBelow relativeTo:_list];
  else [self addSubview:button];
  return button;
}

- (NSButton *)importButton {
  return _import;
}

- (void)setImportTitle:(NSString *)importTitle {
  _importTitle = [importTitle copy];
  _import.title = _importTitle ?: @"";
  _import.hidden = !_importTitle.length;
  [self layOut];
}

- (void)importClicked:(NSButton *)sender {
  if (self.onImport) self.onImport([self.pasteboard stringForType:NSPasteboardTypeString]);
}

- (void)exportClicked:(NSButton *)sender {
  NSUInteger index = [_exports indexOfObjectIdenticalTo:sender];
  NSString *text = index != NSNotFound && self.exportText ? self.exportText(index) : nil;
  if (!text.length) return;
  [self.pasteboard clearContents];
  [self.pasteboard setString:text forType:NSPasteboardTypeString];
  sender.title = @"Copied";
  [self layOut];
  __weak CEEditorView *weakSelf = self;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
    CEEditorView *editor = weakSelf;
    if (!editor || index >= editor->_exportTitles.count || [editor->_exports indexOfObjectIdenticalTo:sender] != index) return;
    sender.title = editor->_exportTitles[index];
    [editor layOut];
  });
}

@end
