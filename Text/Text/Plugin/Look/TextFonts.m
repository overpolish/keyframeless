/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextFonts.h"

#import "TextStrokeFont.h"

#import <CoreText/CoreText.h>

@interface TextFontsBundleMarker : NSObject
@end
@implementation TextFontsBundleMarker
@end

void TextRegisterFontsInDirectory(NSURL *directory) {
  NSMutableArray<NSURL *> *fonts = [NSMutableArray array];
  for (NSURL *file in [NSFileManager.defaultManager contentsOfDirectoryAtURL:directory
                                                  includingPropertiesForKeys:nil
                                                                     options:NSDirectoryEnumerationSkipsHiddenFiles
                                                                       error:NULL]) {
    NSString *extension = file.pathExtension.lowercaseString;
    if ([extension isEqualToString:@"ttf"] || [extension isEqualToString:@"otf"]) [fonts addObject:file];
  }
  // A font already registered fails harmlessly, so registering twice is safe.
  for (NSURL *font in fonts) CTFontManagerRegisterFontsForURL((__bridge CFURLRef)font, kCTFontManagerScopeProcess, NULL);
  // Single-line fonts beside them give their families pen strokes.
  TextRegisterStrokeFontsInDirectory(directory);
}

void TextRegisterBundledFonts(void) {
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSURL *resources = [NSBundle bundleForClass:TextFontsBundleMarker.class].resourceURL;
    if (resources) TextRegisterFontsInDirectory(resources);
  });
}
