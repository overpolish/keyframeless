/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorView_Private.h"

#import "TextShaderHost.h"
#import "TextShaderVocabulary.h"

@implementation TextCreatorView (Code)

- (void)addCodeEditor {
  _editor = [[CEEditorView alloc] initWithFrame:NSZeroRect];
  _editor.names = TextShaderNames();
  _editor.directiveKinds = TextShaderDirectiveKinds();
  _editor.completions = TextShaderCompletions();
  _editor.hidden = YES;
  __weak TextCreatorView *weakSelf = self;
  _editor.onChange = ^(NSString *text) {
    [weakSelf codeChanged:text];
  };
  [self addSubview:_editor];
  _editingTitle = [NSTextField labelWithString:@""];
  _editingTitle.textColor = NSColor.secondaryLabelColor;
  _editingTitle.hidden = YES;
  [self addSubview:_editingTitle];
  _done = [NSButton buttonWithTitle:@"Done" target:self action:@selector(closeEditor:)];
  _done.hidden = YES;
  [self addSubview:_done];
  _declared = @[];
}

- (void)layOutCodeEditorBetween:(CGFloat)bottom and:(CGFloat)top left:(CGFloat)left right:(CGFloat)right {
  _done.frame = NSMakeRect(right - 80, top + 8, 80, 28);
  _editingTitle.frame = NSMakeRect(NSMaxX(_play.frame) + 12, top + 14, MAX(NSMinX(_done.frame) - NSMaxX(_play.frame) - 24, 0), 18);
  _editor.frame = NSMakeRect(left, bottom, MAX(right - left, 0), MAX(top - bottom, 0));
}

static NSArray<NSString *> *TextDeclaredNames(TextLayer *layer) {
  NSMutableArray<NSString *> *names = [NSMutableArray array];
  for (SSParameter *parameter in layer.parameters)
    [names addObject:[NSString stringWithFormat:@"%@ %ld %@", parameter.name, (long)parameter.kind, parameter.label]];
  return names;
}

- (void)editLayer:(TextLayer *)layer {
  _editing = layer;
  _declared = TextDeclaredNames(layer);
  _editor.text = layer.source;
  [self checkCode:layer.source];
  _editingTitle.stringValue = [NSString stringWithFormat:@"Editing %@", layer.title];
  _editor.hidden = _editingTitle.hidden = _done.hidden = NO;
  [self layOut];
  [self.window makeFirstResponder:_editor.textView];
  [self refreshPreview];
}

- (void)closeEditor:(id)sender {
  _editing = nil;
  _editor.hidden = _editingTitle.hidden = _done.hidden = YES;
  [self layOut];
  [self refreshPreview];
}

// The first problem, from the directives or the compiler, on its line.
- (BOOL)checkCode:(NSString *)text {
  SSShader *shader = SSTranspile(text, TextShaderHost.host);
  [_editor showError:shader.error.message line:(NSInteger)shader.error.line];
  return shader.msl != nil;
}

// Code that compiles becomes the layer's own; the panel is rebuilt only when
// the controls it declares change, so typing in the body keeps the panel
// still.
- (void)codeChanged:(NSString *)text {
  TextLayer *layer = _editing;
  if (!layer || ![self checkCode:text] || [text isEqualToString:layer.source]) return;
  [layer setOwnSource:text];
  _editingTitle.stringValue = [NSString stringWithFormat:@"Editing %@", layer.title];
  NSArray<NSString *> *declared = TextDeclaredNames(layer);
  if (![declared isEqualToArray:_declared]) {
    _declared = declared;
    [_panel reload];
  }
  [self refreshPreview];
}

@end
