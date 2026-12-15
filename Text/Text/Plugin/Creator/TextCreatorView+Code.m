/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorView_Private.h"

#import "TextAuthoringGuide.h"
#import "TextCreatorMotion.h"
#import "TextMotionCompletions.h"
#import "TextMotionPresets.h"
#import "TextShaderHost.h"
#import "TextShaderVocabulary.h"
#import "TextStyleExchange.h"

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
  // The schema for writing a style with an assistant, and the style being
  // made, to paste after it when asking for changes.
  _editor.exportTitles = @[ @"Copy Schema", @"Copy Code" ];
  _editor.exportText = ^NSString *(NSUInteger index) {
    TextCreatorView *view = weakSelf;
    return index == 0 ? [view authoringSchema] : TextStyleExchangeText([view currentTemplate]);
  };
  _editor.onPaste = ^BOOL(NSString *text) {
    return [weakSelf pasteStyle:text];
  };
  _editor.importTitle = @"Paste Style";
  _editor.onImport = ^(NSString *text) {
    [weakSelf pasteOrUndo:text];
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
  [titles addObject:@"Motion"];
  _editor.tabTitles = titles;
  if (_editingMotion) {
    // The panel's pop-ups change the motion too; its text follows them.
    NSString *motion = TextCreatorMotionText(_model);
    if (![motion isEqualToString:_editor.text]) _editor.text = motion;
    _editor.selectedTab = layers.count;
    return;
  }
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
  else [self showMotion];
}

- (void)showLayer:(nullable TextLayer *)layer {
  _editing = layer;
  _editingMotion = NO;
  _declared = layer ? TextDeclaredNames(layer) : @[];
  _editor.language = CELanguageGLSL;
  _editor.names = TextShaderNames();
  _editor.completions = TextShaderCompletions();
  _editor.completionsAtCaret = ^NSArray<CECompletion *> *(NSString *text, NSUInteger start) {
    return TextShaderCompletionsAt(text, start);
  };
  _editor.text = layer.source ?: @"";
  [self checkCode:_editor.text];
}

- (void)showMotion {
  _editing = nil;
  _editingMotion = YES;
  _editor.language = CELanguageJSON;
  _editor.names = [NSSet set];
  _editor.completions = @[];
  // Keys and values by their place, a layer's track offering the controls of
  // its layer that move: numbers, points and colours.
  TextCreatorModel *model = _model;
  _editor.completionsAtCaret = ^NSArray<CECompletion *> *(NSString *text, NSUInteger start) {
    NSMutableArray *layers = [NSMutableArray array];
    for (TextLayer *layer in model.layers) {
      NSMutableArray *controls = [NSMutableArray array];
      for (SSParameter *parameter in layer.parameters)
        if (parameter.kind == SSParameterFloat || parameter.kind == SSParameterPoint || parameter.kind == SSParameterColor)
          [controls addObject:@[ parameter.name, parameter.label ]];
      [layers addObject:controls];
    }
    return TextMotionCompletionsAt(text, start, layers);
  };
  _editor.text = TextCreatorMotionText(_model);
  [_editor showError:nil line:0];
}

// The motion's presets as the panel names them, to rebuild the panel only
// when they change.
static NSArray<NSString *> *TextPresetNames(TextCreatorModel *model) {
  NSMutableArray<NSString *> *names = [NSMutableArray array];
  for (TextMotionPhaseKind kind = TextMotionPhaseIn; kind <= TextMotionPhaseWords; ++kind)
    [names addObject:TextMotionPresetName(TextCreatorPhase(model, kind), kind) ?: @"Custom"];
  return names;
}

- (void)motionChanged:(NSString *)text {
  NSArray<NSString *> *before = TextPresetNames(_model);
  NSString *problem = nil;
  NSInteger line = 0;
  if (!TextCreatorTakeMotion(text, _model, &problem, &line)) {
    [_editor showError:problem line:line];
    return;
  }
  [_editor showError:nil line:0];
  [self forgetPaste];
  if (![TextPresetNames(_model) isEqualToArray:before]) [_panel reload];
  [self refreshPreview];
}

// The style being made, as a template that goes no further than the clipboard.
- (TextTemplate *)currentTemplate {
  return [_model templateWithIdentifier:@"creator" number:1];
}

// Nil without the guide, so the button copies nothing rather than a preamble
// promising a reference that is not there.
- (nullable NSString *)authoringSchema {
  NSString *guide = TextAuthoringGuideText();
  if (!guide) return nil;
  NSMutableOrderedSet<NSString *> *fonts = [NSMutableOrderedSet orderedSet];
  for (TextTemplate *textTemplate in [TextTemplateLibrary shared].templates) {
    [fonts addObject:textTemplate.fontName];
    if (textTemplate.look.accent) [fonts addObject:textTemplate.look.accent.fontName];
  }
  return TextAuthoringSchema(guide, fonts.array);
}

// A whole style in the exchange format takes the place of the one being made,
// which Undo Paste can bring back; anything else pastes into the code.
- (BOOL)pasteStyle:(NSString *)text {
  NSString *problem = nil;
  TextTemplate *pasted = TextStyleFromExchange(text, [self currentTemplate], &problem);
  if (!pasted && !problem) return NO;
  if (!pasted) {
    [self showStatus:problem];
    return YES;
  }
  [_model pasteStyleOf:pasted];
  [self styleReplaced];
  _editor.importTitle = @"Undo Paste";
  [self showStatus:@"Pasted a style. Apply to Clip or Save as Template to keep it."];
  return YES;
}

- (void)pasteOrUndo:(nullable NSString *)text {
  if (_model.canUndoPaste) {
    [_model undoPaste];
    [self styleReplaced];
    _editor.importTitle = @"Paste Style";
    [self showStatus:@"Back to the style before the paste."];
  } else if (!text.length || ![self pasteStyle:text]) {
    [self showStatus:@"The clipboard holds no style. Copy the whole reply, with its // #look line."];
  }
}

- (void)forgetPaste {
  if (!_model.canUndoPaste) return;
  [_model forgetPaste];
  _editor.importTitle = @"Paste Style";
}

// The panel, code and preview follow a style that replaced the one showing.
- (void)styleReplaced {
  _editing = nil;
  _editingMotion = NO;
  [_panel reload];
  [self refreshCodeTabs];
  [self refreshPreview];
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
  if (_editingMotion) {
    [self motionChanged:text];
    return;
  }
  TextLayer *layer = _editing;
  if (!layer || ![self checkCode:text] || [text isEqualToString:layer.source]) return;
  [layer setOwnSource:text];
  [self forgetPaste];
  NSArray<NSString *> *declared = TextDeclaredNames(layer);
  if (![declared isEqualToArray:_declared]) {
    _declared = declared;
    [_panel reload];
  }
  [self refreshCodeTabs];
  [self refreshPreview];
}

@end
