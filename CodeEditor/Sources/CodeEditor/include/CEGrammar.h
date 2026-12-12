/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// GLSL colouring for the editor: comments, preprocessor lines, numbers,
// keywords and types, function calls, the names a host provides and the
// source's own uniforms, and Mirage-style directive comments over the comment
// colour: `// #kind` in green when `directiveKinds` holds it (any `#word`
// when nil) and its `key=value` attributes as keys, strings and numbers.
@interface CEGrammar : NSObject
@property(nonatomic, copy) NSSet<NSString *> *names;
@property(nonatomic, copy, nullable) NSSet<NSString *> *directiveKinds;
// Colours every character of `storage`, marking line `errorLine` (from 1; 0
// for none) behind its text.
- (void)colourStorage:(NSTextStorage *)storage errorLine:(NSInteger)errorLine;
@end

// The names `uniform <type> <name>;` declarations in `source` give.
NSSet<NSString *> *CEDeclaredUniforms(NSString *source);

// The range of line `line` (from 1) in `text`, NSNotFound past its end.
NSRange CERangeOfLine(NSString *text, NSInteger line);

NS_ASSUME_NONNULL_END
