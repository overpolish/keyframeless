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
  __weak TextCreatorView *weakSelf = self;
  _editor.onChange = ^(NSString *text) {
    [weakSelf codeChanged:text];
  };
  _editor.onSelectTab = ^(NSUInteger index) {
    [weakSelf pickTab:index];
  };
  [self addSubview:_editor];
  _declared = @[];
  [self refreshCodeTabs];
}

- (void)layOutCodeEditorBetween:(CGFloat)bottom and:(CGFloat)top left:(CGFloat)left right:(CGFloat)right {
  _editor.frame = NSMakeRect(left, bottom, MAX(right - left, 0), MAX(top - bottom, 0));
}

// The layers front first, as the panel lists them.
- (NSArray<TextLayer *> *)tabLayers {
  return _model.layers.reverseObjectEnumerator.allObjects;
}

static NSArray<NSString *> *TextDeclaredNames(TextLayer *layer) {
  NSMutableArray<NSString *> *names = [NSMutableArray array];
  for (SSParameter *parameter in layer.parameters)
    [names addObject:[NSString stringWithFormat:@"%@ %ld %@", parameter.name, (long)parameter.kind, parameter.label]];
  return names;
}

- (void)refreshCodeTabs {
  NSArray<TextLayer *> *layers = [self tabLayers];
  NSMutableArray<NSString *> *titles = [NSMutableArray array];
  for (TextLayer *layer in layers) [titles addObject:layer.title];
  _editor.tabTitles = titles;
  NSUInteger index = _editing ? [layers indexOfObjectIdenticalTo:_editing] : NSNotFound;
  if (index == NSNotFound) {
    [self showLayer:layers.firstObject];
    index = 0;
  }
  _editor.selectedTab = index;
}

- (void)editLayer:(TextLayer *)layer {
  NSUInteger index = [[self tabLayers] indexOfObjectIdenticalTo:layer];
  if (index == NSNotFound) return;
  [self showLayer:layer];
  _editor.selectedTab = index;
  [self.window makeFirstResponder:_editor.textView];
}

- (void)pickTab:(NSUInteger)index {
  NSArray<TextLayer *> *layers = [self tabLayers];
  if (index < layers.count) [self showLayer:layers[index]];
}

- (void)showLayer:(nullable TextLayer *)layer {
  _editing = layer;
  _declared = layer ? TextDeclaredNames(layer) : @[];
  _editor.text = layer.source ?: @"";
  [self checkCode:_editor.text];
}

// The first problem, from the directives or the compiler, on its line.
- (BOOL)checkCode:(NSString *)text {
  if (!text.length) {
    [_editor showError:nil line:0];
    return NO;
  }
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
  NSArray<NSString *> *declared = TextDeclaredNames(layer);
  if (![declared isEqualToArray:_declared]) {
    _declared = declared;
    [_panel reload];
  }
  [self refreshCodeTabs];
  [self refreshPreview];
}

@end
