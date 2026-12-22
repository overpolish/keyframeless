/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "ICHostCursor.h"

// LunaKit, Final Cut Pro's and Motion's interface framework, as installed.
static NSBundle *ICLunaKit(void) {
  static NSBundle *lunaKit;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    for (NSString *identifier in @[ @"com.apple.FinalCut", @"com.apple.motionapp" ]) {
      NSURL *app = [NSWorkspace.sharedWorkspace URLForApplicationWithBundleIdentifier:identifier];
      NSURL *framework = [app URLByAppendingPathComponent:@"Contents/Frameworks/LunaKit.framework"];
      NSBundle *bundle = framework ? [NSBundle bundleWithURL:framework] : nil;
      if ([bundle URLForResource:@"LKCursor" withExtension:@"plist"]) {
        lunaKit = bundle;
        break;
      }
    }
  });
  return lunaKit;
}

NSCursor *ICHostCursor(NSString *name) {
  static NSMutableDictionary<NSString *, NSCursor *> *cursors;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    cursors = [NSMutableDictionary dictionary];
  });
  @synchronized(cursors) {
    if (cursors[name]) return cursors[name];
    NSBundle *lunaKit = ICLunaKit();
    NSImage *image = [lunaKit imageForResource:name];
    // LKCursor.plist lists the shared cursors and SRCursor.plist the editing
    // tools' cursors, such as SelectKeyframe.
    NSDictionary *hotspot = nil;
    for (NSString *list in @[ @"LKCursor", @"SRCursor" ]) {
      NSDictionary *hotspots = [NSDictionary dictionaryWithContentsOfURL:[lunaKit URLForResource:list withExtension:@"plist"]];
      if ([hotspots[name] isKindOfClass:NSDictionary.class]) hotspot = hotspots[name];
      if (hotspot) break;
    }
    if (!image || !hotspot) return nil;
    // LKCursor.plist gives the hotspot from the image's top-left corner, as
    // NSCursor takes it.
    NSPoint point = NSMakePoint([hotspot[@"hotspotx"] doubleValue], [hotspot[@"hotspoty"] doubleValue]);
    cursors[name] = [[NSCursor alloc] initWithImage:image hotSpot:point];
    return cursors[name];
  }
}

NSCursor *ICKeyframeCursor(void) {
  return ICHostCursor(@"SelectKeyframe") ?: NSCursor.arrowCursor;
}

NSCursor *ICResizeLeftRightCursor(void) {
  return ICHostCursor(@"ResizeLeftRightCursor") ?: NSCursor.resizeLeftRightCursor;
}
