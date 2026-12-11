/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStyle.h"

// Whether `font` is really the face asked for: Core Text hands back a
// substitute rather than failing when a name matches nothing.
static BOOL TextFontAnswersTo(CTFontRef font, NSString *name) {
  NSString *postScript = CFBridgingRelease(CTFontCopyPostScriptName(font));
  NSString *full = CFBridgingRelease(CTFontCopyFullName(font));
  NSString *family = CFBridgingRelease(CTFontCopyFamilyName(font));
  for (NSString *candidate in @[ postScript ?: @"", full ?: @"", family ?: @"" ])
    if ([candidate caseInsensitiveCompare:name] == NSOrderedSame) return YES;
  return NO;
}

CTFontRef TextFontNamed(NSString *name, CGFloat size) {
  if (!name.length) return NULL;
  CTFontRef font = CTFontCreateWithName((__bridge CFStringRef)name, size, NULL);
  if (font && TextFontAnswersTo(font, name)) return font;
  if (font) CFRelease(font);
  // A bare family name picks the family's regular face.
  NSDictionary *attributes = @{(__bridge NSString *)kCTFontFamilyNameAttribute : name};
  CTFontDescriptorRef descriptor = CTFontDescriptorCreateWithAttributes((__bridge CFDictionaryRef)attributes);
  font = CTFontCreateWithFontDescriptor(descriptor, size, NULL);
  CFRelease(descriptor);
  if (font && TextFontAnswersTo(font, name)) return font;
  if (font) CFRelease(font);
  return NULL;
}

@implementation TextStyle

- (instancetype)initWithFontName:(NSString *)fontName
                            size:(CGFloat)size
                          colour:(TextColour)colour
                     lineSpacing:(CGFloat)lineSpacing
                        tracking:(CGFloat)tracking {
  if ((self = [super init])) {
    _fontName = [fontName copy];
    _size = size;
    _colour = colour;
    _lineSpacing = lineSpacing;
    _tracking = tracking;
  }
  return self;
}

- (instancetype)initWithFontName:(NSString *)fontName size:(CGFloat)size colour:(TextColour)colour {
  return [self initWithFontName:fontName size:size colour:colour lineSpacing:0 tracking:0];
}

- (CTFontRef)createFont {
  CTFontRef font = TextFontNamed(self.fontName, self.size);
  return font ?: CTFontCreateUIFontForLanguage(kCTFontUIFontSystem, self.size, NULL);
}

@end
