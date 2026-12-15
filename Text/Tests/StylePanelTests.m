/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The Style panel: what a template offers, grouped by layer, front first;
// values updated in place; an edit written to the clip's look in one undo
// step.
#import "InspectorHost.h"
#import "TextLookJSON.h"
#import "TextParameters.h"
#import "TextStylePanel.h"
#import "TextShaderLibrary.h"
#import "TextStyleRow.h"

#import <assert.h>
#import <stdio.h>

static NSString *const TextShadowLook =
    @"{\"layers\": [{\"shader\": \"shadow\", \"values\": {\"uColor\": \"#00000066\"}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"outline\", \"values\": {\"uColor\": \"#ff0000\", \"uWidth\": 0.04}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"face\"}]}";

static NSString *Hex(NSView *row) {
  return ((ICColorRow *)row).hexField.stringValue;
}

// The front layer's group comes first, each a heading over a colour row
// showing the look's value; a new value with the same controls updates the
// rows in place; a look offering nothing says so.
static void testGroupsShowTheOfferedControls(void) {
  TextStylePanel *panel = [[TextStylePanel alloc] initWithFrame:NSMakeRect(0, 0, 320, 400)];
  [panel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  NSArray<NSView *> *rows = panel.rows;
  assert(rows.count == 4 && [((NSTextField *)rows[0]).stringValue isEqualToString:@"Outline"]);
  assert([rows[1] isKindOfClass:ICColorRow.class] && [((ICColorRow *)rows[1]).titleLabel.stringValue isEqualToString:@"Color"]);
  assert([((NSTextField *)rows[2]).stringValue isEqualToString:@"Shadow"] && [rows[3] isKindOfClass:ICColorRow.class]);
  assert([Hex(rows[1]) isEqualToString:@"#ff0000ff"] && [Hex(rows[3]) isEqualToString:@"#00000066"]);
  NSString *bluer = [TextShadowLook stringByReplacingOccurrencesOfString:@"#ff0000" withString:@"#0000ff"];
  [panel showLook:[TextLook lookWithJSONString:bluer]];
  assert(panel.rows[1] == rows[1] && [Hex(rows[1]) isEqualToString:@"#0000ffff"]);
  [panel showLook:[TextLook lookWithJSONString:@"{\"layers\": [{\"shader\": \"face\"}]}"]];
  assert(panel.rows.count == 1 && [panel.rows[0] isKindOfClass:ICEmptyState.class]);
}

// Changing the outline's colour rewrites that value in the clip's Look
// parameter, once, in one host action and one undo step named for it, and
// leaves the rest of the look as it was.
static void testEditsRewriteTheLook(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterLook)] = TextShadowLook;
  host.values[@(TextParameterTemplate)] = @2;
  TextStyleRow *row = [[TextStyleRow alloc] initWithAPIManager:host clock:[[KFInspectorClock alloc] initWithManager:host]];
  [row.stylePanel showLook:[TextLook lookWithJSONString:TextShadowLook]];
  ICColorRow *outline = (ICColorRow *)row.stylePanel.rows[1];
  outline.onChange([NSColor colorWithSRGBRed:0 green:1 blue:0 alpha:1]);
  assert(host.writes == 1 && host.depthAtWrite == 1 && host.undoDepthAtWrite == 1);
  assert([host.undoName isEqualToString:@"Outline Color"]);
  TextLook *written = [TextLook lookWithJSONString:host.values[@(TextParameterLook)]];
  assert([written.layers[1] valueNamed:@"uColor" fallback:0].y == 1 && [written.layers[1] valueNamed:@"uWidth" fallback:0].x == 0.04f);
  assert(fabsf([written.layers[0] valueNamed:@"uColor" fallback:0].w - 0.4f) < 0.01f && [written.layers[1].exposed isEqualToArray:@[ @"uColor" ]]);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    [TextShaderLibrary useDirectory:[NSURL fileURLWithPath:@(getenv("KF_SHADERS"))]];
    testGroupsShowTheOfferedControls();
    testEditsRewriteTheLook();
  }
  puts("StylePanelTests: offered controls grouped by layer, values in place, edits written to the look in one undo step passed");
  return 0;
}
