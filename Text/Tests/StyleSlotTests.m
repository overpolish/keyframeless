/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// Style slots: keyframing a control claims a free slot, named, shown and keyed
// at the playhead, and keys it there again after; frames interpolate between
// a slot's keyframes; a slot the renderer finds without keyframes after its
// claim is freed; slots follow the template's controls.
#import "InspectorHost.h"
#import "TextExposure.h"
#import "TextLookJSON.h"
#import "TextParameters.h"
#import "TextShaderLibrary.h"
#import "TextStyleSlots.h"

#import <assert.h>
#import <stdio.h>

static NSString *const TextShadowLook =
    @"{\"layers\": [{\"shader\": \"shadow\", \"values\": {\"uColor\": \"#00000066\"}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"outline\", \"values\": {\"uColor\": \"#ff0000\", \"uWidth\": 0.04}, \"expose\": [\"uColor\"]},"
    @" {\"shader\": \"face\"}]}";
static NSString *const Outline = @"1:uColor", *const Shadow = @"0:uColor";
static const simd_float4 Red = {1, 0, 0, 1}, Blue = {0, 0, 1, 1};

static InspectorHost *Host(void) {
  InspectorHost *host = [InspectorHost new];
  host.values[@(TextParameterLook)] = TextShadowLook;
  host.values[@(TextParameterStyleSlots)] = @"";
  for (UInt32 slot = TextParameterStyleSlotFirst; slot < TextParameterStyleSlotFirst + TextStyleSlotCount; ++slot) {
    host.values[@(slot)] = [TextStyleSlotValue emptyValue];
    host.flags[@(slot)] = @(kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_HIDDEN);
  }
  return host;
}

static CMTime At(double seconds) {
  return CMTimeMakeWithSeconds(seconds, 600);
}

static BOOL Hidden(InspectorHost *host, UInt32 slot) {
  return (host.flags[@(slot)].unsignedIntValue & kFxParameterFlag_HIDDEN) != 0;
}

static simd_float4 Value(TextLook *look, NSString *key) {
  for (TextExposedGroup *group in TextExposedGroups(look))
    for (SSParameter *parameter in group.parameters)
      if ([TextStyleControlKey(group.layerIndex, parameter.name) isEqualToString:key])
        return [look.layers[group.layerIndex] valueForParameter:parameter];
  return (simd_float4){-1, -1, -1, -1};
}

static BOOL Near(simd_float4 a, simd_float4 b) {
  return simd_reduce_max(simd_abs(a - b)) < 0.01f;
}

// The first keyframe on a control claims the first free slot: listed, named
// for the control, shown, and keyed at the playhead with the value. The same
// control keys its own slot again; another control claims the next.
static void testKeyframingClaimsASlot(void) {
  InspectorHost *host = Host();
  UInt32 slot = TextStyleSlotKeyframe(host, At(1), Outline, @"Outline Color", Red);
  assert(slot == TextParameterStyleSlotFirst && [TextStyleSlotsClaimed(host) isEqualToArray:@[ @(slot) ]]);
  assert([host.names[@(slot)] isEqualToString:@"Outline Color"] && !Hidden(host, slot));
  NSArray *keys = host.keyframes[@(slot)];
  assert(keys.count == 1 && [keys[0][0] doubleValue] == 1 && [((TextStyleSlotValue *)keys[0][1]).control isEqualToString:Outline]);
  assert(TextStyleSlotKeyframe(host, At(3), Outline, @"Outline Color", Blue) == slot && host.keyframes[@(slot)].count == 2);
  assert(TextStyleSlotKeyframe(host, At(2), Shadow, @"Shadow Color", Blue) == slot + 1);
  assert(TextStyleSlotHolding(host, At(0), Shadow) == slot + 1 && TextStyleSlotHolding(host, At(0), @"0:uWidth") == 0);
  NSSet *both = [NSSet setWithObjects:Outline, Shadow, nil];
  assert([[NSSet setWithArray:TextStyleSlotsKeyframeTimes(host, At(0)).allKeys] isEqualToSet:both]);
}

// A frame takes each keyframed control between its keyframes, linearly, and
// the nearest outside them, leaving the rest as the look has them; with
// nothing keyframed it lists no keyframes. The panel shows the value the host
// holds at the playhead.
static void testFramesInterpolateBetweenKeyframes(void) {
  InspectorHost *idle = Host();
  TextLook *look = [TextLook lookWithJSONString:TextShadowLook];
  TextStyleSlotsApply(idle, At(2), look);
  assert(idle.keyframeCalls == 0 && Near(Value(look, Outline), Red));
  InspectorHost *host = Host();
  TextStyleSlotKeyframe(host, At(1), Outline, @"Outline Color", Red);
  TextStyleSlotKeyframe(host, At(3), Outline, @"Outline Color", Blue);
  for (NSArray *sample in @[ @[ @0, @0 ], @[ @2, @0.5 ], @[ @4, @1 ] ]) {
    TextLook *frame = [TextLook lookWithJSONString:TextShadowLook];
    TextStyleSlotsApply(host, At([sample[0] doubleValue]), frame);
    assert(Near(Value(frame, Outline), simd_mix(Red, Blue, [sample[1] floatValue])));
    assert(Near(Value(frame, Shadow), (simd_float4){0, 0, 0, 0.4f}));
  }
  TextLook *held = [TextLook lookWithJSONString:TextShadowLook];
  TextStyleSlotsApplyHeld(host, At(2), held);
  assert(Near(Value(held, Outline), Red));
}

// A slot is freed once the renderer finds it without keyframes, in a count
// begun more than a second after its claim, as the host adds a keyframe a
// little after it is asked: off the list, unnamed, hidden and empty. A count
// taken before a claim does not free the slot claimed after it.
static void testEmptiedSlotsAreFreed(void) {
  InspectorHost *host = Host();
  TextLook *look = [TextLook lookWithJSONString:TextShadowLook];
  UInt32 slot = TextStyleSlotKeyframe(host, At(1), Outline, @"Outline Color", Red);
  assert(!TextStyleSlotLostKeyframes(host, slot));
  NSMutableArray *added = host.keyframes[@(slot)];
  host.keyframes[@(slot)] = [NSMutableArray array];
  TextStyleSlotsApply(host, At(1), look);
  assert(!TextStyleSlotLostKeyframes(host, slot));
  host.keyframes[@(slot)] = added;
  [NSThread sleepForTimeInterval:1.1];
  TextStyleSlotsApply(host, At(1), look);
  assert(!TextStyleSlotLostKeyframes(host, slot));
  [host.keyframes[@(slot)] removeAllObjects];
  TextStyleSlotsApply(host, At(1), look);
  assert(TextStyleSlotLostKeyframes(host, slot));
  TextStyleSlotRelease(host, At(1), slot);
  assert(!TextStyleSlotsClaimed(host).count && [host.names[@(slot)] isEqualToString:@""] && Hidden(host, slot));
  assert(!TextStyleSlotsKeyframeTimes(host, At(1)).count);
  assert(TextStyleSlotKeyframe(host, At(2), Outline, @"Outline Color", Blue) == slot && !TextStyleSlotLostKeyframes(host, slot));
}

// The renderer's keyframe times are each control's, in order; the diamond
// deletes the keyframe at the playhead found among them, within half a frame,
// and nothing between keyframes.
static void testKeyframesAreDeletedAtThePlayhead(void) {
  InspectorHost *host = Host();
  TextStyleSlotKeyframe(host, At(1), Outline, @"Outline Color", Red);
  UInt32 slot = TextStyleSlotKeyframe(host, At(3), Outline, @"Outline Color", Blue);
  assert([TextStyleSlotsKeyframeTimes(host, At(1))[Outline] isEqualToArray:@[]]);
  TextStyleSlotsApply(host, At(2), [TextLook lookWithJSONString:TextShadowLook]);
  assert([TextStyleSlotsKeyframeTimes(host, At(1))[Outline] isEqualToArray:(@[ @1, @3 ])]);
  assert(!TextStyleSlotDeleteKeyframe(host, At(2), Outline) && host.keyframes[@(slot)].count == 2);
  assert(TextStyleSlotDeleteKeyframe(host, At(3.01), Outline) && host.keyframes[@(slot)].count == 1);
  assert([TextStyleSlotsKeyframeTimes(host, At(1))[Outline] isEqualToArray:@[ @1 ]] && !TextStyleSlotLostKeyframes(host, slot));
  assert(TextStyleSlotDeleteKeyframe(host, At(1), Outline) && ![TextStyleSlotsKeyframeTimes(host, At(1))[Outline] count]);
}

// A template that does not offer a keyframed control hides its slot, keeping
// its keyframes; one that does shows it again, named for the control, as a
// name given at run time may not outlast the project.
static void testSlotsFollowTheTemplate(void) {
  InspectorHost *host = Host();
  UInt32 outline = TextStyleSlotKeyframe(host, At(1), Outline, @"Outline Color", Red);
  UInt32 shadow = TextStyleSlotKeyframe(host, At(1), Shadow, @"Shadow Color", Blue);
  NSString *outlineOnly = [TextShadowLook stringByReplacingOccurrencesOfString:@"\"values\": {\"uColor\": \"#00000066\"}, \"expose\": [\"uColor\"]"
                                                                    withString:@"\"values\": {\"uColor\": \"#00000066\"}"];
  TextStyleSlotsFollowLook(host, At(1), [TextLook lookWithJSONString:outlineOnly]);
  assert(!Hidden(host, outline) && Hidden(host, shadow) && host.keyframes[@(shadow)].count == 1);
  host.names[@(outline)] = @"";
  TextStyleSlotsFollowLook(host, At(1), [TextLook lookWithJSONString:TextShadowLook]);
  assert(!Hidden(host, outline) && !Hidden(host, shadow) && [host.names[@(outline)] isEqualToString:@"Outline Color"]);
}

int main(void) {
  @autoreleasepool {
    [TextShaderLibrary useDirectory:[NSURL fileURLWithPath:@(getenv("KF_SHADERS"))]];
    testKeyframingClaimsASlot();
    testFramesInterpolateBetweenKeyframes();
    testEmptiedSlotsAreFreed();
    testKeyframesAreDeletedAtThePlayhead();
    testSlotsFollowTheTemplate();
  }
  puts("StyleSlotTests: keyframes claim, key and free slots, frames interpolate between them, the diamond deletes the one at the playhead, and slots follow the template passed");
  return 0;
}
