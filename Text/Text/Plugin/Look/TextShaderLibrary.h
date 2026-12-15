/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// The shaders Text ships, one `<identifier>.glsl` file each in the bundle's
// resources: the face, outline, shadow, glow and background, the marks on the
// said word, and the rest the templates use. A shader's title comes from a
// `// #title "Word Glow"` line, or its identifier.
@interface TextShaderLibrary : NSObject
// The plug-in's own shaders.
@property(class, nonatomic, readonly) TextShaderLibrary *shared;
// Makes `shared` read `directory`, as tests do with the source tree's.
+ (void)useDirectory:(NSURL *)directory;
- (instancetype)initWithDirectory:(NSURL *)directory;
// The face, outline, shadow, glow, background, pill, underline and word glow
// first, as they are most often added, then the rest by name.
@property(nonatomic, readonly, copy) NSArray<NSString *> *identifiers;
- (nullable NSString *)sourceForShader:(NSString *)identifier;
- (NSString *)titleForShader:(NSString *)identifier;
// The SF Symbol a shader's title line names for its controls in the Style
// panel, as `// #title "Outline" symbol="pencil.and.outline"`; nil for none.
+ (nullable NSString *)symbolInSource:(NSString *)source;
@end

NS_ASSUME_NONNULL_END
