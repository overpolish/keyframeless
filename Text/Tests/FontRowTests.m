/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "InspectorHost.h"
#import "TextFontRow.h"
#import "TextFonts.h"
#import "TextParameters.h"
#import "TextStrokeFont.h"
#import "TextTemplate.h"

#import <assert.h>
#import <stdio.h>

static void Choose(ICPopUpButton *menu, NSString *title) {
  [menu.menu.delegate menuNeedsUpdate:menu.menu];
  [menu selectItemWithTitle:title];
  assert(menu.selectedItem);
  [menu sendAction:menu.action to:menu.target];
}

// The row shows the stored face on refresh, an empty value as the default
// face, and stays disabled until the host can be read.
static void testRefreshShowsTheStoredFace(void) {
  InspectorHost *host = [InspectorHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:clock];
  assert(!row.enabled);
  host.values[@(TextParameterFontName)] = @"Helvetica-Bold";
  [row refreshInspectorValuesInAction:host];
  assert(row.enabled && [row.fontName isEqualToString:@"Helvetica-Bold"]);
  assert([row.styleMenu.titleOfSelectedItem isEqualToString:@"Bold"]);
  host.values[@(TextParameterFontName)] = @"";
  [row refreshInspectorValuesInAction:host];
  assert([row.fontName isEqualToString:TextDefaultFontName]);
}

// A pick writes Font Name once, inside one host action and one undo group
// named for the edit.
static void testPicksWriteOneUndoStep(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterFontName)] = @"Helvetica";
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row refreshInspectorValuesInAction:host];
  Choose(row.styleMenu, @"Bold");
  assert(host.writes == 1 && [host.values[@(TextParameterFontName)] isEqualToString:@"Helvetica-Bold"]);
  assert(host.depthAtWrite == 1 && host.undoDepthAtWrite == 1 && [host.undoName isEqualToString:@"Change Font"]);
  assert(host.actionDepth == 0 && host.undoDepth == 0);
}

// When the host turns the write down, the row goes back to the stored face
// rather than showing a pick that was never saved.
static void testRefusedWritesShowTheStoredFace(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterFontName)] = @"Helvetica";
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:clock];
  // The clock refreshes only views it holds, which the row joins on screen.
  [clock addView:row];
  [row refreshInspectorValuesInAction:host];
  host.refuseWrites = YES;
  Choose(row.styleMenu, @"Bold");
  assert(host.writes == 1 && [row.fontName isEqualToString:@"Helvetica"]);
  [clock removeView:row];
}

// The templates' faces, registered for the process alone, show under their
// family and style, even where the system lists a family of the same name
// without them.
static void testBundledFacesShowByFamily(void) {
  NSURL *fonts = [NSURL fileURLWithPath:@(getenv("KF_FONTS"))];
  for (NSURL *file in [NSFileManager.defaultManager contentsOfDirectoryAtURL:fonts includingPropertiesForKeys:nil options:0 error:NULL])
    if ([file.pathExtension isEqualToString:@"ttf"])
      CTFontManagerRegisterFontsForURL((__bridge CFURLRef)file, kCTFontManagerScopeProcess, NULL);
  InspectorHost *host = [InspectorHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:clock];
  for (NSArray<NSString *> *face in @[ @[ @"Inter-Regular_SemiBold", @"Inter" ], @[ @"Montserrat-ExtraBold", @"Montserrat" ] ]) {
    host.values[@(TextParameterFontName)] = face[0];
    [row refreshInspectorValuesInAction:host];
    ICFontFace *found = [ICFontCatalog.installed faceNamed:face[0]];
    assert(found && [found.familyName isEqualToString:face[1]] && found.styleName.length);
    assert([row.familyMenu.titleOfSelectedItem isEqualToString:face[1]]);
  }
}

// A template that writes with a pen offers only the fonts with real pen
// strokes, and one that limits nothing offers every font again.
static void testTemplatesLimitTheFonts(void) {
  TextRegisterFontsInDirectory([NSURL fileURLWithPath:@(getenv("KF_FONTS"))]);
  InspectorHost *host = [InspectorHost new];
  TextFontRow *row = [[TextFontRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  row.templateLibrary = [[TextTemplateLibrary alloc] initWithBundledDirectory:[NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))]
                                                                userDirectory:nil];
  host.values[@(TextParameterFontName)] = @"EMSAllure-Regular";
  // Pen, which writes with a pen.
  host.values[@(TextParameterTemplate)] = @24;
  [row refreshInspectorValuesInAction:host];
  NSArray<NSString *> *pens = TextStrokeFont.families;
  assert(pens.count >= 6 && [row.catalog.familyNames isEqualToArray:pens]);
  [row.familyMenu.menu.delegate menuNeedsUpdate:row.familyMenu.menu];
  NSArray<NSString *> *offered = [row.familyMenu.itemArray valueForKey:@"title"];
  assert([offered containsObject:@"EMS Brush"] && ![offered containsObject:@"Helvetica Neue"]);
  assert([row.familyMenu.titleOfSelectedItem isEqualToString:@"EMS Allure"]);
  host.values[@(TextParameterTemplate)] = @1;
  [row refreshInspectorValuesInAction:host];
  assert(row.catalog == ICFontCatalog.installed);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testBundledFacesShowByFamily();
    testRefreshShowsTheStoredFace();
    testPicksWriteOneUndoStep();
    testRefusedWritesShowTheStoredFace();
    testTemplatesLimitTheFonts();
  }
  puts("FontRowTests passed");
  return 0;
}
