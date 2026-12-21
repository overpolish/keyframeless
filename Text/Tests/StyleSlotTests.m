/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Text's Style slots on PoseLanes: a look's controls described for their slots,
// claiming through them, the look taking keyframed controls' values as they
// move into each keypose, switches changing at theirs, and slots following
// the controls the template offers.
#import "InspectorHost.h"
#import "TextExposure.h"
#import "TextLookJSON.h"
#import "TextShaderLibrary.h"
#import "TextState.h"
#import "TextStyleSlots.h"

#import <assert.h>
#import <stdio.h>

static NSString *const TextSlotLook =
    @"{\"layers\": [{\"shader\": \"background\", \"expose\": [\"uPerLine\"]},"
    @" {\"shader\": \"extrude\", \"expose\": [\"uDepth\"]},"
    @" {\"shader\": \"outline\", \"values\": {\"uColor\": \"#ff0000\", \"uWidth\": 0.04}, \"expose\": [\"uColor\", \"uWidth\"]},"
    @" {\"shader\": \"face\"}]}";
static NSString *const Outline = @"2:uColor", *const Depth = @"1:uDepth", *const PerLine = @"0:uPerLine";

static InspectorHost *Host(void) {
  TextStyleSlotsRegister();
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterLook)] = TextSlotLook;
  host.values[@(TextParameterStyleSlots)] = @"";
  for (UInt32 slot = TextParameterStyleSlotFirst; slot < TextParameterStyleSlotFirst + TextStyleSlotCount; ++slot) {
    host.values[@(slot)] = [KFPose emptyPose];
    host.flags[@(slot)] = @(kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_HIDDEN);
  }
  return host;
}

static CMTime At(double seconds) {
  return CMTimeMakeWithSeconds(seconds, 600);
}

static SSParameter *Parameter(TextLook *look, NSString *key) {
  for (TextExposedGroup *group in TextExposedGroups(look))
    for (SSParameter *parameter in group.parameters)
      if ([TextStyleControlKey(group.layerIndex, parameter.name) isEqualToString:key]) return parameter;
  return nil;
}

static NSUInteger LayerOf(NSString *key) {
  return (NSUInteger)[key substringToIndex:1].integerValue;
}

static KFSlotControl *Control(NSString *key) {
  TextLook *look = [TextLook lookWithJSONString:TextSlotLook];
  return TextStyleSlotControl(look, LayerOf(key), Parameter(look, key));
}

static UInt32 Key(InspectorHost *host, double seconds, NSString *key, simd_float4 value) {
  KFSlotControl *control = Control(key);
  return KFSlotKey(host, At(seconds), control, TextStyleSlotValues(control, value));
}

static simd_float4 Frame(InspectorHost *host, double seconds, NSString *key) {
  TextLook *frame = [TextLook lookWithJSONString:TextSlotLook];
  TextStyleSlotsApply(host, At(seconds), frame);
  return [frame.layers[LayerOf(key)] valueForParameter:Parameter(frame, key)];
}

// Within half an 8-bit step, as the look keeps a colour in hex.
static BOOL Close(double a, double b) {
  return fabs(a - b) < 0.5 / 255 + 1e-6;
}

// A colour is four numbers, a point two and a switch one, which changes at
// its keyposes; each slot is named for its layer and label and keyed with the
// value as the shader takes it.
static void testControlsDescribeTheirSlots(void) {
  KFSlotControl *outline = Control(Outline), *depth = Control(Depth), *perLine = Control(PerLine);
  assert(outline.componentCount == 4 && !outline.isSwitch && [outline.name isEqualToString:@"Outline Color"]);
  assert(depth.componentCount == 2 && perLine.componentCount == 1 && perLine.isSwitch);
  assert([TextStyleSlotValues(depth, (simd_float4){0.2f, 0.3f, 9, 9}) isEqualToArray:(@[ @0.2f, @0.3f ])]);
  InspectorHost *host = Host();
  UInt32 slot = Key(host, 1, Outline, (simd_float4){1, 0, 0, 1});
  assert(slot == TextParameterStyleSlotFirst && [host.values[@(TextParameterStyleSlots)] isEqualToString:@"31=2:uColor"]);
  assert([host.names[@(slot)] isEqualToString:@"Outline Color"] && Key(host, 1, Depth, (simd_float4){0.2f, 0.3f}) == slot + 1);
}

// The look takes a keyframed control's value as it holds and moves into each
// keypose; a switch changes at its keypose; the rest keep the look's own.
static void testLookTakesSlotValues(void) {
  InspectorHost *host = Host();
  Key(host, 1, Outline, (simd_float4){1, 0, 0, 1});
  Key(host, 3, Outline, (simd_float4){0, 0, 1, 1});
  Key(host, 1, PerLine, (simd_float4){0});
  Key(host, 3, PerLine, (simd_float4){1});
  assert(Close(Frame(host, 2.4, Outline).z, 0) && Close(Frame(host, 2.75, Outline).z, 0.5) && Close(Frame(host, 4, Outline).z, 1));
  assert(Frame(host, 2.99, PerLine).x == 0 && Frame(host, 3, PerLine).x == 1);
  assert(Close(Frame(host, 2, @"2:uWidth").x, 0.04));
}

// A template that does not offer a keyframed control hides its slot, keeping
// its keyframes; one that does shows it again, named for the control.
static void testSlotsFollowTheTemplate(void) {
  InspectorHost *host = Host();
  UInt32 outline = Key(host, 1, Outline, (simd_float4){1, 0, 0, 1});
  UInt32 depth = Key(host, 1, Depth, (simd_float4){0.2f, 0.3f});
  NSString *outlineOnly = [TextSlotLook stringByReplacingOccurrencesOfString:@", \"expose\": [\"uDepth\"]" withString:@""];
  TextStyleSlotsFollowLook(host, [TextLook lookWithJSONString:outlineOnly]);
  assert(!(host.flags[@(outline)].unsignedIntValue & kFxParameterFlag_HIDDEN));
  assert((host.flags[@(depth)].unsignedIntValue & kFxParameterFlag_HIDDEN) && host.keyframes[@(depth)].count == 1);
  host.names[@(depth)] = @"";
  TextStyleSlotsFollowLook(host, [TextLook lookWithJSONString:TextSlotLook]);
  assert(!(host.flags[@(depth)].unsignedIntValue & kFxParameterFlag_HIDDEN) && [host.names[@(depth)] isEqualToString:@"Extrude Depth"]);
}

// Size has its own slot, named for it, over the corner handles' range; the
// size comes from Text's Size parameter until keyframed and from the slot
// after, Added Motion swinging it by its share of that range.
static void testSizeIsKeyframedInItsSlot(void) {
  InspectorHost *host = Host();
  KFSlotControl *size = TextStyleSizeControl();
  assert([size.key isEqualToString:@"text:uSize"] && [size.name isEqualToString:@"Size"] && size.componentCount == 1);
  assert(size.lower[0].doubleValue == 8 && size.upper[0].doubleValue == 400);
  assert(TextStyleSlotsSize(host, At(2), 100) == 100);
  UInt32 slot = KFSlotKey(host, At(1), size, @[ @60 ]);
  KFSlotKey(host, At(3), size, @[ @120 ]);
  assert(slot && [host.values[@(TextParameterStyleSlots)] isEqualToString:@"31=text:uSize"]);
  assert(TextStyleSlotsSize(host, At(1), 100) == 60 && TextStyleSlotsSize(host, At(3), 100) == 120);
  assert(fabs(TextStyleSlotsSize(host, At(2.75), 100) - 90) < 1e-6);
  KFSlotChangeKeypose(host, At(3), size.key, ^(KFPose *keypose) {
    return [keypose poseByReplacingAddedMotion:MTAddedMotionWave];
  });
  double peak = 0;
  for (double t = 4; t < 9; t += 0.01) peak = fmax(peak, fabs(TextStyleSlotsSize(host, At(t), 100) - 120));
  assert(peak > 19 && peak <= 392 * 0.05 + 1e-6);
}

// The text renders at Text's Size until Size is keyframed, and at its slot's
// value after.
static void testRenderUsesTheKeyframedSize(void) {
  InspectorHost *host = Host();
  NSDictionary<NSNumber *, id> *parameters = @{
    @(TextParameterString) : @"Text",
    @(TextParameterFontName) : @"Helvetica",
    @(TextParameterSize) : @100,
    @(TextParameterColour) : @[ @1, @1, @1, @1 ],
    @(TextParameterLineSpacing) : @0,
    @(TextParameterTracking) : @0,
    @(TextParameterAlignment) : @1,
    @(TextParameterAnchor) : @1,
    @(TextParameterWidth) : @0,
    @(TextParameterPosition) : @[ @0.5, @0.5 ],
    @(TextParameterAnimateIn) : @YES,
    @(TextParameterAnimateOut) : @YES,
  };
  [host.values addEntriesFromDictionary:parameters];
  assert([TextState stateFromAPIManager:host atTime:At(3)].style.size == 100);
  KFSlotKey(host, At(1), TextStyleSizeControl(), @[ @60 ]);
  KFSlotKey(host, At(3), TextStyleSizeControl(), @[ @120 ]);
  assert([TextState stateFromAPIManager:host atTime:At(3)].style.size == 120);
  assert([TextState stateFromAPIManager:host atTime:At(1)].style.size == 60);
}

int main(void) {
  @autoreleasepool {
    [TextShaderLibrary useDirectory:[NSURL fileURLWithPath:@(getenv("KF_SHADERS"))]];
    testControlsDescribeTheirSlots();
    testLookTakesSlotValues();
    testSlotsFollowTheTemplate();
    testSizeIsKeyframedInItsSlot();
    testRenderUsesTheKeyframedSize();
  }
  puts("StyleSlotTests: controls described for their slots, the look taking eased slot values and switches at their keyposes, slots following the template, and Size keyframed in its own slot and rendered from it passed");
  return 0;
}
