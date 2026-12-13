/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "ICFontRow.h"
#import "InspectorTokens.h"

#import <assert.h>
#import <stdio.h>

static ICFontFace *Face(NSString *family, NSString *style, NSString *name, NSInteger weight, BOOL italic) {
  return [[ICFontFace alloc] initWithPostScriptName:name styleName:style familyName:family weight:weight italic:italic];
}

// Two families with different sets of faces, listed out of order.
static ICFontCatalog *Catalog(void) {
  return [[ICFontCatalog alloc] initWithFaces:@[
    Face(@"Serif Ten", @"Regular", @"SerifTen-Regular", 5, NO),
    Face(@"Serif Ten", @"Italic", @"SerifTen-Italic", 5, YES),
    Face(@"Sans 2", @"Light", @"Sans2-Light", 3, NO),
    Face(@"Sans 2", @"Regular", @"Sans2-Regular", 5, NO),
    Face(@"Sans 2", @"Bold", @"Sans2-Bold", 9, NO),
    Face(@"Sans 2", @"Bold Italic", @"Sans2-BoldItalic", 9, YES),
  ]];
}

static NSArray<NSString *> *Titles(NSPopUpButton *menu) {
  return [menu.itemArray valueForKey:@"title"];
}

// Families sort as Finder sorts names, so "Sans 2" comes before "Sans 10".
static void testFamiliesSortNaturally(void) {
  ICFontCatalog *catalog = [[ICFontCatalog alloc] initWithFaces:@[
    Face(@"Sans 10", @"Regular", @"Sans10", 5, NO), Face(@"Sans 2", @"Regular", @"Sans2", 5, NO),
    Face(@"Mono", @"Regular", @"Mono", 5, NO)
  ]];
  assert([catalog.familyNames isEqualToArray:(@[ @"Mono", @"Sans 2", @"Sans 10" ])]);
  assert([catalog faceNamed:@"Sans10"] && ![catalog faceNamed:@"Sans1"]);
}

// Changing family keeps slant before weight, then the nearest weight, and
// with nothing to match picks the regular face.
static void testNearestFaceAcrossFamilies(void) {
  ICFontCatalog *catalog = Catalog();
  ICFontFace *italic = [catalog faceNamed:@"SerifTen-Italic"];
  assert([[catalog faceInFamily:@"Sans 2" matching:italic].postScriptName isEqualToString:@"Sans2-BoldItalic"]);
  ICFontFace *bold = [catalog faceNamed:@"Sans2-Bold"];
  assert([[catalog faceInFamily:@"Serif Ten" matching:bold].postScriptName isEqualToString:@"SerifTen-Regular"]);
  assert([[catalog faceInFamily:@"Sans 2" matching:nil].postScriptName isEqualToString:@"Sans2-Regular"]);
  assert(![catalog faceInFamily:@"Nothing" matching:nil]);
}

// The row shows the stored face's family and its faces, without loading the
// full family list until that menu opens.
static void testRowShowsTheStoredFace(void) {
  ICFontRow *row = [[ICFontRow alloc] initWithLabel:@"Font" catalog:Catalog()];
  row.fontName = @"Sans2-Bold";
  assert([Titles(row.familyMenu) isEqualToArray:@[ @"Sans 2" ]]);
  assert([Titles(row.styleMenu) isEqualToArray:(@[ @"Light", @"Regular", @"Bold", @"Bold Italic" ])]);
  assert([row.styleMenu.titleOfSelectedItem isEqualToString:@"Bold"] && row.styleMenu.enabled);
  [row.familyMenu.menu.delegate menuNeedsUpdate:row.familyMenu.menu];
  assert([Titles(row.familyMenu) isEqualToArray:(@[ @"Sans 2", @"Serif Ten" ])]);
  assert([row.familyMenu.titleOfSelectedItem isEqualToString:@"Sans 2"]);
}

// Closed, the pop-ups show the family in its regular face and the style in
// the chosen face, at the inspector's readout size; a missing face shows in
// the readout font.
static void testClosedMenusPreviewTheFace(void) {
  ICFontRow *row = [[ICFontRow alloc] initWithLabel:@"Font" catalog:ICFontCatalog.installed];
  row.fontName = @"Courier-Bold";
  assert([row.familyMenu.readoutFont.familyName isEqualToString:@"Courier"] && row.familyMenu.readoutFont.pointSize == 11);
  assert([row.styleMenu.readoutFont.fontName isEqualToString:@"Courier-Bold"] && row.styleMenu.readoutFont.pointSize == 11);
  row.fontName = @"Elsewhere-Heavy";
  assert([row.familyMenu.readoutFont isEqual:[NSFont systemFontOfSize:11]]);
}

// Picking a family reports the nearest face in it, and picking a style
// reports that face; picking what is already shown reports nothing.
static void testChoicesReportFaces(void) {
  ICFontRow *row = [[ICFontRow alloc] initWithLabel:@"Font" catalog:Catalog()];
  row.fontName = @"Sans2-BoldItalic";
  NSMutableArray<NSString *> *reported = [NSMutableArray array];
  row.onFontChange = ^(NSString *name) {
    [reported addObject:name];
  };
  [row.familyMenu.menu.delegate menuNeedsUpdate:row.familyMenu.menu];
  [row.familyMenu selectItemWithTitle:@"Serif Ten"];
  [row.familyMenu sendAction:row.familyMenu.action to:row.familyMenu.target];
  assert([reported isEqualToArray:@[ @"SerifTen-Italic" ]] && [row.fontName isEqualToString:@"SerifTen-Italic"]);
  assert([Titles(row.styleMenu) isEqualToArray:(@[ @"Regular", @"Italic" ])]);
  [row.styleMenu selectItemWithTitle:@"Regular"];
  [row.styleMenu sendAction:row.styleMenu.action to:row.styleMenu.target];
  [row.styleMenu selectItemWithTitle:@"Regular"];
  [row.styleMenu sendAction:row.styleMenu.action to:row.styleMenu.target];
  assert([reported isEqualToArray:(@[ @"SerifTen-Italic", @"SerifTen-Regular" ])]);
}

// A face this Mac does not have keeps its name on show, marked missing, with
// no styles to pick, and picking a family replaces it with that family's
// regular face.
static void testMissingFacesStayNamed(void) {
  ICFontRow *row = [[ICFontRow alloc] initWithLabel:@"Font" catalog:Catalog()];
  row.fontName = @"Elsewhere-Heavy";
  assert([Titles(row.familyMenu) isEqualToArray:@[ @"Elsewhere-Heavy" ]]);
  assert([Titles(row.styleMenu) isEqualToArray:@[ @"Missing" ]] && !row.styleMenu.enabled);
  __block NSString *reported = nil;
  row.onFontChange = ^(NSString *name) {
    reported = name;
  };
  [row.familyMenu.menu.delegate menuNeedsUpdate:row.familyMenu.menu];
  [row.familyMenu selectItemWithTitle:@"Sans 2"];
  [row.familyMenu sendAction:row.familyMenu.action to:row.familyMenu.target];
  assert([reported isEqualToString:@"Sans2-Regular"]);
}

// Disabled, neither menu responds and the label dims; the style menu stays
// off for a missing face when re-enabled.
// A catalog limited to some families offers only those, and a row given it
// lists only them; the face shown, outside them, shows as missing until one
// is picked.
static void testLimitedCatalogs(void) {
  ICFontCatalog *limited = [Catalog() catalogOfFamilies:@[ @"Serif Ten", @"Nowhere" ]];
  assert([limited.familyNames isEqualToArray:@[ @"Serif Ten" ]] && [limited facesOfFamily:@"Serif Ten"].count == 2);
  assert(![limited faceNamed:@"Sans2-Bold"]);
  ICFontRow *row = [[ICFontRow alloc] initWithLabel:@"Font" catalog:Catalog()];
  row.fontName = @"Sans2-Bold";
  row.catalog = limited;
  assert([Titles(row.styleMenu) isEqualToArray:@[ @"Missing" ]] && !row.styleMenu.enabled);
  [row.familyMenu.menu.delegate menuNeedsUpdate:row.familyMenu.menu];
  assert([Titles(row.familyMenu) containsObject:@"Serif Ten"] && ![Titles(row.familyMenu) containsObject:@"Sans 2"]);
  row.catalog = Catalog();
  assert([row.styleMenu.titleOfSelectedItem isEqualToString:@"Bold"] && row.styleMenu.enabled);
}

static void testEnabledState(void) {
  ICFontRow *row = [[ICFontRow alloc] initWithLabel:@"Font" catalog:Catalog()];
  row.fontName = @"Elsewhere-Heavy";
  row.enabled = NO;
  assert(!row.familyMenu.enabled && !row.styleMenu.enabled);
  row.enabled = YES;
  row.fontName = @"Elsewhere-Heavy";
  assert(row.familyMenu.enabled && !row.styleMenu.enabled);
}

// The pop-ups sit in the value column, side by side, the face's chevron ending
// on the inspector's value edge, where the host's values end.
static void testLayoutKeepsToTheValueColumn(void) {
  ICFontRow *row = [[ICFontRow alloc] initWithLabel:@"Font" catalog:Catalog()];
  row.frame = NSMakeRect(0, 0, 400, ICInspectorRowHeight);
  [row layout];
  assert(NSMinX(row.familyMenu.frame) >= NSMaxX(row.titleLabel.frame));
  assert(NSMaxX(row.familyMenu.frame) < NSMinX(row.styleMenu.frame));
  assert(fabs(NSMaxX(row.styleMenu.frame) - ICPopUpChevronEndInset - ICInspectorValueEdge(400)) < 0.5);
  assert(fabs(ICInspectorValueEdge(400) - 306) < 0.5);
  assert(NSWidth(row.familyMenu.frame) > NSWidth(row.styleMenu.frame));
}

// The installed catalog holds real faces and no private system families.
static void testInstalledCatalog(void) {
  ICFontCatalog *catalog = ICFontCatalog.installed;
  assert(catalog == ICFontCatalog.installed && catalog.familyNames.count > 0);
  for (NSString *family in catalog.familyNames) assert(![family hasPrefix:@"."]);
  ICFontFace *helvetica = [catalog faceNamed:@"Helvetica-Bold"];
  assert(helvetica && [helvetica.familyName isEqualToString:@"Helvetica"] && helvetica.weight > 5);
  // Courier loads by name though macOS may leave it out of its font lists;
  // asking for one of its faces brings the whole family in.
  ICFontFace *courier = [catalog faceNamed:@"Courier-Bold"];
  assert(courier && [catalog.familyNames containsObject:@"Courier"] && [catalog facesOfFamily:@"Courier"].count >= 2);
  assert(![catalog faceNamed:@"Elsewhere-Heavy"]);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testFamiliesSortNaturally();
    testNearestFaceAcrossFamilies();
    testRowShowsTheStoredFace();
    testClosedMenusPreviewTheFace();
    testChoicesReportFaces();
    testMissingFacesStayNamed();
    testLimitedCatalogs();
    testEnabledState();
    testLayoutKeepsToTheValueColumn();
    testInstalledCatalog();
  }
  puts("FontRowTests: sorting, nearest faces, stored and missing faces, limited catalogs, face previews, choices, layout passed");
  return 0;
}
