/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextOSC_Private.h"

#import "TextDrag.h"
#import "TextFonts.h"
#import "TextParameters.h"
#import "TextSaidWordValue.h"
#import "TextStyleSlots.h"

@implementation TextOSC {
  // The geometry and box when the drag began; drags are measured from them.
  TextGeometry _pressGeometry;
  CGRect _pressBox;
  CGFloat _pressPadding;
}

// The control can be made before the plugin, and lays out the same fonts.
+ (void)initialize {
  if (self == TextOSC.class) TextRegisterBundledFonts();
}

// The frame the render lays the text out in. Text is a filter on the title's
// background, and Final Cut Pro renders that in the title template's own size,
// scaled to the project's, while the object is the project-sized layer under
// it; the input is the template-sized frame (docs/host/on-screen-controls.md).
- (CGSize)frameSize {
  NSUInteger width = 0, height = 0;
  double aspect = 1;
  [[self oscAPI] inputWidth:&width height:&height pixelAspectRatio:&aspect];
  return width && height ? CGSizeMake(width, height) : [super frameSize];
}

// The box surrounds what a background draws around the text too, so the
// handles sit on its edge and a press on it takes the text. While editing,
// the handles hide and the box is the text's own, so every press on the text
// edits it.
- (NSUInteger)boxes:(OSCBox *)boxes capacity:(NSUInteger)capacity atTime:(CMTime)time {
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  if (!capacity || !state) return 0;
  TextLayout *layout = [state layoutForFrame:[self frameSize]];
  if (!layout) return 0;
  if ([self isEditing]) {
    boxes[0] = (OSCBox){layout.box, TextOSCPartText, OSCHandlesNone};
    return 1;
  }
  boxes[0] = (OSCBox){TextPaddedBox(state, layout), TextOSCPartText, OSCHandlesCorners | OSCHandlesLeftRight};
  return 1 + [self pointBoxes:boxes + 1 capacity:capacity - 1 state:state layout:layout];
}

- (BOOL)beginDrag:(OSCDrag)drag atTime:(CMTime)time {
  TextState *state = [TextState stateFromAPIManager:self.apiManager atTime:time];
  if (!state) return NO;
  TextLayout *layout = [state layoutForFrame:drag.frame];
  if (drag.part >= TextOSCPartFirstPoint) return layout && [self beginPointDrag:drag state:state layout:layout];
  if (drag.part != TextOSCPartText) return NO;
  if ([self beginEditingPress:drag text:state.text layout:layout]) return YES;
  if (!layout) return NO;
  CGRect box = layout.box;
  @synchronized(self) {
    _pressGeometry = (TextGeometry){state.style.size, state.style.lineSpacing, state.placement};
    _pressBox = box;
    _pressPadding = state.look.boxPadding * state.style.size;
  }
  return YES;
}

// Writes only what the handle can change, so a drag adds no keyframes to the
// parameters it leaves alone.
- (BOOL)continueDrag:(OSCDrag)drag atTime:(CMTime)time {
  if ([self isSelecting]) return [self extendSelection:drag atTime:time];
  if (drag.part >= TextOSCPartFirstPoint) return [self continuePointDrag:drag atTime:time];
  TextGeometry start;
  CGRect box;
  CGFloat padding;
  @synchronized(self) {
    start = _pressGeometry;
    box = _pressBox;
    padding = _pressPadding;
  }
  CGPoint delta = CGPointMake(drag.point.x - drag.press.x, drag.point.y - drag.press.y);
  BOOL fromCentre = (drag.modifiers & kFxModifierKey_OPTION) != 0;
  TextGeometry next = TextDragGeometry(start, box, padding, drag.handle, delta, drag.frame, fromCentre);
  id<FxParameterSettingAPI_v5> set = [self.apiManager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  if (!set) return NO;
  BOOL corner = OSCHandleIsCorner(drag.handle), side = drag.handle == OSCHandleLeft || drag.handle == OSCHandleRight;
  // Scaling or widening about the centre leaves Position alone only when
  // Position is the centre, along the axes the handle moves.
  CGPoint unit = TextAnchorUnit(start.placement);
  BOOL centred = unit.x == 0.5 && (side || unit.y == 0.5);
  BOOL wrote = YES;
  // A keyframed Size is keyed in its slot, which overrides the parameter.
  KFSlotControl *sizeControl = TextStyleSizeControl();
  if (corner && KFSlotHolding(self.apiManager, sizeControl.key))
    wrote &= KFSlotKey(self.apiManager, time, sizeControl, @[ @(next.size) ]) != 0;
  else if (corner) wrote &= [set setFloatValue:next.size toParameter:TextParameterSize atTime:time];
  if (corner && start.lineSpacing != 0)
    wrote &= [set setFloatValue:next.lineSpacing toParameter:TextParameterLineSpacing atTime:time];
  if (side || (corner && start.placement.width > 0))
    wrote &= [set setFloatValue:next.placement.width toParameter:TextParameterWidth atTime:time];
  if (drag.handle == OSCHandleBody || !fromCentre || !centred)
    wrote &= [set setXValue:next.placement.position.x
                     YValue:next.placement.position.y
                toParameter:TextParameterPosition
                     atTime:time];
  return wrote;
}

// Placing the caret or selecting writes nothing, so it opens no undo group.
- (NSString *)undoNameForDrag:(OSCDrag)drag {
  if ([self isSelecting]) return nil;
  if (drag.part >= TextOSCPartFirstPoint) return @"Move Point";
  if (OSCHandleIsCorner(drag.handle)) return @"Scale Text";
  if (drag.handle == OSCHandleBody) return @"Move Text";
  return @"Change Text Width";
}

// The same table as the plugin's, as the host may decode through either.
- (NSSet<Class> *)classesForCustomParameterID:(UInt32)parameterID {
  return TextCustomParameterClasses(parameterID);
}

@end
