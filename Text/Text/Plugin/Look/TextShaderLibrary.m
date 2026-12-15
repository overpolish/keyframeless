/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextShaderLibrary.h"

static TextShaderLibrary *TextSharedShaders;

@implementation TextShaderLibrary {
  NSDictionary<NSString *, NSString *> *_sources;
}

+ (TextShaderLibrary *)shared {
  @synchronized(self) {
    if (!TextSharedShaders) TextSharedShaders = [[self alloc] initWithDirectory:[NSBundle bundleForClass:self].resourceURL];
    return TextSharedShaders;
  }
}

+ (void)useDirectory:(NSURL *)directory {
  @synchronized(self) {
    TextSharedShaders = [[self alloc] initWithDirectory:directory];
  }
}

- (instancetype)initWithDirectory:(NSURL *)directory {
  if (!(self = [super init])) return nil;
  NSMutableDictionary<NSString *, NSString *> *sources = [NSMutableDictionary dictionary];
  NSArray<NSURL *> *files = [NSFileManager.defaultManager contentsOfDirectoryAtURL:directory
                                                         includingPropertiesForKeys:nil
                                                                            options:0
                                                                              error:NULL];
  for (NSURL *file in files) {
    if (![file.pathExtension isEqualToString:@"glsl"]) continue;
    NSString *source = [NSString stringWithContentsOfURL:file encoding:NSUTF8StringEncoding error:NULL];
    if (source) sources[file.URLByDeletingPathExtension.lastPathComponent] = source;
  }
  _sources = sources;
  NSArray<NSString *> *usual = @[ @"face", @"outline", @"shadow", @"glow", @"background", @"pill", @"underline", @"wordGlow" ];
  NSMutableArray<NSString *> *identifiers = [NSMutableArray array];
  for (NSString *identifier in usual)
    if (sources[identifier]) [identifiers addObject:identifier];
  for (NSString *identifier in [sources.allKeys sortedArrayUsingSelector:@selector(compare:)])
    if (![usual containsObject:identifier]) [identifiers addObject:identifier];
  _identifiers = identifiers;
  return self;
}

- (NSString *)sourceForShader:(NSString *)identifier {
  return _sources[identifier];
}

+ (NSString *)symbolInSource:(NSString *)source {
  static NSRegularExpression *pattern;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    pattern = [NSRegularExpression regularExpressionWithPattern:@"^\\s*//\\s*#title\\s+\"[^\"]*\"\\s+symbol=\"([^\"]+)\""
                                                        options:NSRegularExpressionAnchorsMatchLines
                                                          error:NULL];
  });
  NSTextCheckingResult *match = [pattern firstMatchInString:source options:0 range:NSMakeRange(0, source.length)];
  return match ? [source substringWithRange:[match rangeAtIndex:1]] : nil;
}

- (NSString *)titleForShader:(NSString *)identifier {
  static NSRegularExpression *pattern;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    pattern = [NSRegularExpression regularExpressionWithPattern:@"^\\s*//\\s*#title\\s+\"([^\"]+)\""
                                                        options:NSRegularExpressionAnchorsMatchLines
                                                          error:NULL];
  });
  NSString *source = _sources[identifier] ?: @"";
  NSTextCheckingResult *match = [pattern firstMatchInString:source options:0 range:NSMakeRange(0, source.length)];
  if (match) return [source substringWithRange:[match rangeAtIndex:1]];
  return identifier.length ? [[identifier substringToIndex:1].uppercaseString stringByAppendingString:[identifier substringFromIndex:1]]
                           : @"Shader";
}

@end
