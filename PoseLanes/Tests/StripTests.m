/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The timing strip: the clip across its width, keyposes and ramp starts found
// under the pointer, and what a press does: seek to a keypose, scrub, move a
// keypose or set a ramp's length, on frames or snapped with Command held, and
// ask for a keypose's menu.
#import <assert.h>
#import <stdio.h>

@import PoseLanes;

static NSWindow *window;
static NSMutableArray<NSString *> *reported;

static KFPose *Keypose(double value, double duration, MTAddedMotion motion) {
  KFPose *pose = [[KFPose keyposeWithValues:@[ @(value) ]] poseByReplacingAddedMotion:motion];
  return [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:duration]];
}

// A clip of 10 seconds over 400 points, its frames a tenth of a second, with
// keyposes at 1, 3 (half a second in) and 6 (a second in, then a wave).
static KFTimingStrip *Strip(void) {
  window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 412, KFTimingStripHeight)
                                       styleMask:NSWindowStyleMaskBorderless
                                         backing:NSBackingStoreBuffered
                                           defer:NO];
  window.releasedWhenClosed = NO;
  KFTimingStrip *strip = [[KFTimingStrip alloc] initWithFrame:NSMakeRect(0, 0, 412, KFTimingStripHeight)];
  [window.contentView addSubview:strip];
  strip.clipStart = 0;
  strip.clipEnd = 10;
  strip.frameDuration = 0.1;
  strip.playhead = 2.03;
  strip.control = [[KFSlotControl alloc] initWithKey:@"0:uWidth" name:@"Width" componentCount:1 switch:NO lower:@[ @0 ] upper:@[ @2 ]];
  strip.keyposes = @[
    [KFKeypose keyposeAt:1 pose:Keypose(0, 0.5, MTAddedMotionNone)], [KFKeypose keyposeAt:3 pose:Keypose(2, 0.5, MTAddedMotionNone)],
    [KFKeypose keyposeAt:6 pose:Keypose(1, 1, MTAddedMotionWave)]
  ];
  reported = [NSMutableArray array];
  strip.onSeek = ^(double seconds) {
    [reported addObject:[NSString stringWithFormat:@"seek %g", seconds]];
  };
  strip.onMove = ^(double from, double to) {
    [reported addObject:[NSString stringWithFormat:@"move %g %g", from, to]];
  };
  strip.onLength = ^(double keypose, double seconds) {
    [reported addObject:[NSString stringWithFormat:@"length %g %g", keypose, seconds]];
  };
  return strip;
}

static NSEvent *Mouse(NSEventType type, CGFloat x, NSEventModifierFlags modifiers) {
  return [NSEvent mouseEventWithType:type location:NSMakePoint(x, KFTimingStripHeight / 2) modifierFlags:modifiers timestamp:0
                        windowNumber:window.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
}

// Presses at `from`, drags through `through` and releases there.
static void Drag(KFTimingStrip *strip, CGFloat from, NSArray<NSNumber *> *through, NSEventModifierFlags modifiers) {
  [strip mouseDown:Mouse(NSEventTypeLeftMouseDown, from, modifiers)];
  CGFloat last = from;
  for (NSNumber *x in through) {
    last = x.doubleValue;
    [strip mouseDragged:Mouse(NSEventTypeLeftMouseDragged, last, modifiers)];
  }
  [strip mouseUp:Mouse(NSEventTypeLeftMouseUp, last, modifiers)];
}

static BOOL Near(double a, double b) {
  return fabs(a - b) < 1e-9;
}

// The clip spans the strip inside its insets; a keypose and a ramp start are
// found within a few points of where they are drawn.
static void testStripPlacesTheClip(void) {
  KFTimingStrip *strip = Strip();
  assert(Near([strip xForTime:0], 6) && Near([strip xForTime:10], 406) && Near([strip timeForX:206], 5));
  assert(Near([strip rampStartOf:1], 2.5) && Near([strip rampStartOf:2], 5) && Near([strip rampStartOf:0], 1));
  assert([strip keyposeAtPoint:NSMakePoint(128, 9)] == 1 && [strip keyposeAtPoint:NSMakePoint(200, 9)] == -1);
  assert([strip rampStartAtPoint:NSMakePoint(107, 9)] == 1 && [strip rampStartAtPoint:NSMakePoint(206, 9)] == 2);
  assert([strip rampStartAtPoint:NSMakePoint(300, 9)] == -1);
  strip.control = [[KFSlotControl alloc] initWithKey:@"0:uShown" name:@"Shown" componentCount:1 switch:YES lower:nil upper:nil];
  assert([strip rampStartAtPoint:NSMakePoint(107, 9)] == -1);
}

// A click on a keypose seeks to it; a press elsewhere scrubs, on frames; a
// drag moves a keypose, past its neighbours if need be, or sets a ramp's
// length; with Command held the time snaps to the playhead or another
// keypose within reach.
static void testPressesSeekMoveAndSetLengths(void) {
  KFTimingStrip *strip = Strip();
  Drag(strip, [strip xForTime:3], @[], 0);
  assert([reported isEqualToArray:@[ @"seek 3" ]]);
  [reported removeAllObjects];
  Drag(strip, [strip xForTime:4.53], @[ @([strip xForTime:8.02]), @([strip xForTime:8.04]) ], 0);
  assert([reported isEqualToArray:(@[ @"seek 4.5", @"seek 8" ])]);
  [reported removeAllObjects];
  Drag(strip, [strip xForTime:3], @[ @([strip xForTime:3.01]) ], 0);
  assert([reported isEqualToArray:@[ @"seek 3" ]]);
  [reported removeAllObjects];
  Drag(strip, [strip xForTime:3], @[ @([strip xForTime:5]), @([strip xForTime:7.04]) ], 0);
  assert([reported isEqualToArray:@[ @"move 3 7" ]]);
  [reported removeAllObjects];
  Drag(strip, [strip xForTime:5], @[ @([strip xForTime:4]) ], 0);
  assert([reported isEqualToArray:@[ @"length 6 2" ]]);
  [reported removeAllObjects];
  Drag(strip, [strip xForTime:5], @[ @([strip xForTime:6.5]) ], 0);
  assert([reported isEqualToArray:@[ @"length 6 0" ]]);
  [reported removeAllObjects];
  Drag(strip, [strip xForTime:1], @[ @([strip xForTime:2.1]) ], 0);
  Drag(strip, [strip xForTime:1], @[ @([strip xForTime:2.1]) ], NSEventModifierFlagCommand);
  strip.snapTimes = @[ @8.55 ];
  Drag(strip, [strip xForTime:1], @[ @([strip xForTime:8.6]) ], NSEventModifierFlagCommand);
  assert([reported isEqualToArray:(@[ @"move 1 2.1", @"move 1 2.03", @"move 1 8.55" ])]);
}

// A right click or Control-click on a keypose asks for that keypose's menu;
// elsewhere it asks for none.
static void testKeyposesOfferTheirMenu(void) {
  KFTimingStrip *strip = Strip();
  NSMutableArray<NSNumber *> *asked = [NSMutableArray array];
  strip.keyposeMenu = ^NSMenu *(NSUInteger index) {
    [asked addObject:@(index)];
    return nil;
  };
  [strip rightMouseDown:Mouse(NSEventTypeRightMouseDown, [strip xForTime:6], 0)];
  [strip mouseDown:Mouse(NSEventTypeLeftMouseDown, [strip xForTime:1], NSEventModifierFlagControl)];
  [strip rightMouseDown:Mouse(NSEventTypeRightMouseDown, [strip xForTime:4.5], 0)];
  assert([asked isEqualToArray:(@[ @2, @0 ])]);
}

// The strip drawn into a bitmap, `scale` pixels to a point.
static NSBitmapImageRep *Drawn(KFTimingStrip *strip) {
  NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                     pixelsWide:(NSInteger)NSWidth(strip.bounds)
                                                                     pixelsHigh:(NSInteger)NSHeight(strip.bounds)
                                                                  bitsPerSample:8
                                                                samplesPerPixel:4
                                                                       hasAlpha:YES
                                                                       isPlanar:NO
                                                                 colorSpaceName:NSDeviceRGBColorSpace
                                                                    bytesPerRow:0
                                                                   bitsPerPixel:0];
  [NSGraphicsContext saveGraphicsState];
  NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap];
  [strip drawRect:strip.bounds];
  [NSGraphicsContext restoreGraphicsState];
  return bitmap;
}

// The lane is one unbroken line from end to end, with nothing drawn along
// the middle besides it, and the playhead is a neutral grey line.
static void testLineIsWholeAndPlayheadGrey(void) {
  KFTimingStrip *strip = Strip();
  strip.playhead = 8.5;
  NSBitmapImageRep *bitmap = Drawn(strip);
  NSInteger playheadX = (NSInteger)round([strip xForTime:8.5]);
  for (NSInteger x = (NSInteger)ceil([strip xForTime:0]); x <= (NSInteger)floor([strip xForTime:10]); ++x) {
    BOOL inked = NO;
    // The background is faint; the grey before the first keypose is drawn at
    // half strength.
    for (NSInteger y = 0; y < bitmap.pixelsHigh && !inked; ++y) inked = [bitmap colorAtX:x y:y].alphaComponent > 0.3;
    assert(inked);
  }
  // Before the first keypose the value sits at its lowest, so the middle of
  // the strip is bare there.
  for (NSInteger y = 5; y < bitmap.pixelsHigh - 5; ++y) assert([bitmap colorAtX:20 y:y].alphaComponent < 0.2);
  NSColor *playhead = [[bitmap colorAtX:playheadX y:1] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
  assert(playhead.alphaComponent > 0.5 && fabs(playhead.redComponent - playhead.blueComponent) < 0.1 &&
         fabs(playhead.redComponent - playhead.greenComponent) < 0.1);
}

// The inked row nearest the top of column `x`, counting rows from the top.
static NSInteger InkedRow(NSBitmapImageRep *bitmap, NSInteger x) {
  for (NSInteger y = 0; y < bitmap.pixelsHigh; ++y)
    if ([bitmap colorAtX:x y:y].alphaComponent > 0.3) return y;
  return -1;
}

// A small move on a control with a wide range still spans the strip's
// height, and a value that never changes lies along the middle.
static void testLinesFillTheStrip(void) {
  KFTimingStrip *strip = Strip();
  strip.control = [[KFSlotControl alloc] initWithKey:@"text:uSize" name:@"Size" componentCount:1 switch:NO lower:@[ @8 ] upper:@[ @400 ]];
  strip.keyposes = @[ [KFKeypose keyposeAt:2 pose:Keypose(100, 0.5, MTAddedMotionNone)], [KFKeypose keyposeAt:5 pose:Keypose(107, 1, MTAddedMotionNone)] ];
  strip.playhead = 0;
  NSBitmapImageRep *bitmap = Drawn(strip);
  NSInteger before = InkedRow(bitmap, (NSInteger)[strip xForTime:1]), after = InkedRow(bitmap, (NSInteger)[strip xForTime:8]);
  assert(before > after && before - after >= (NSInteger)KFTimingStripHeight - 8);
  strip.keyposes = @[ [KFKeypose keyposeAt:2 pose:Keypose(100, 0.5, MTAddedMotionNone)], [KFKeypose keyposeAt:5 pose:Keypose(100, 1, MTAddedMotionNone)] ];
  NSInteger flat = InkedRow(Drawn(strip), (NSInteger)[strip xForTime:3.5]);
  assert(labs(flat - (NSInteger)KFTimingStripHeight / 2) <= 2);
}

// The colour of the line in column `x`.
static NSColor *InkAt(NSBitmapImageRep *bitmap, NSInteger x) {
  NSColor *strongest = nil;
  for (NSInteger y = 0; y < bitmap.pixelsHigh; ++y) {
    NSColor *pixel = [[bitmap colorAtX:x y:y] colorUsingColorSpace:NSColorSpace.sRGBColorSpace];
    if (pixel.alphaComponent > strongest.alphaComponent) strongest = pixel;
  }
  return strongest;
}

// A hold, wiggling or not, is drawn in the host's accent and only the
// transition into the next keypose in the warning yellow.
static void testTransitionsAreGoldAndHoldsAccent(void) {
  KFTimingStrip *strip = Strip();
  strip.keyposes = @[ [KFKeypose keyposeAt:2 pose:Keypose(0, 0.5, MTAddedMotionWiggle)], [KFKeypose keyposeAt:5 pose:Keypose(2, 1, MTAddedMotionNone)] ];
  strip.playhead = 0;
  NSBitmapImageRep *bitmap = Drawn(strip);
  NSColor *hold = InkAt(bitmap, (NSInteger)[strip xForTime:3]), *transition = InkAt(bitmap, (NSInteger)[strip xForTime:4.6]);
  assert(hold.blueComponent > hold.redComponent + 0.2 && transition.redComponent > transition.blueComponent + 0.2);
}

static NSData *Render(KFTimingStrip *strip) {
  NSBitmapImageRep *rep = [strip bitmapImageRepForCachingDisplayInRect:strip.bounds];
  [strip cacheDisplayInRect:strip.bounds toBitmapImageRep:rep];
  return [NSData dataWithBytes:rep.bitmapData length:(NSUInteger)(rep.bytesPerRow * rep.pixelsHigh)];
}

// The pointer over a ramp start lights it and shows the cursor for dragging
// an edge; over a keypose, which a press would take first, it shows the
// keyframe cursor and lights none, over nothing it shows neither, and leaving
// the strip puts it out.
static void testRampStartsLightUnderThePointer(void) {
  KFTimingStrip *strip = Strip();
  NSData *plain = Render(strip);
  assert([strip cursorAtPoint:NSMakePoint(107, 9)] == ICResizeLeftRightCursor());
  assert([strip cursorAtPoint:NSMakePoint(46, 9)] == ICKeyframeCursor() && [strip cursorAtPoint:NSMakePoint(300, 9)] == nil);
  [strip mouseMoved:Mouse(NSEventTypeMouseMoved, 107, 0)];
  assert(strip.hoverRamp == 1 && ![Render(strip) isEqualToData:plain]);
  [strip mouseMoved:Mouse(NSEventTypeMouseMoved, 46, 0)];
  assert(strip.hoverRamp == -1 && [Render(strip) isEqualToData:plain]);
  [strip mouseMoved:Mouse(NSEventTypeMouseMoved, 206, 0)];
  assert(strip.hoverRamp == 2);
  [strip mouseExited:[NSEvent enterExitEventWithType:NSEventTypeMouseExited location:NSMakePoint(500, 9) modifierFlags:0 timestamp:0
                                        windowNumber:window.windowNumber context:nil eventNumber:0 trackingNumber:0 userData:NULL]];
  assert(strip.hoverRamp == -1 && [Render(strip) isEqualToData:plain]);
  // After a press releases over a ramp start it stays lit.
  Drag(strip, 107, @[ @120, @107 ], 0);
  assert(strip.hoverRamp == 1);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testStripPlacesTheClip();
    testPressesSeekMoveAndSetLengths();
    testKeyposesOfferTheirMenu();
    testLineIsWholeAndPlayheadGrey();
    testLinesFillTheStrip();
    testTransitionsAreGoldAndHoldsAccent();
    testRampStartsLightUnderThePointer();
  }
  puts("StripTests: the clip placed across the strip, presses seeking, scrubbing, moving keyposes and setting lengths on frames or snapped, keypose menus, the lane one whole line with a grey playhead, lines filling the strip, transitions gold and holds in the accent, ramp starts lit with a drag cursor and keyposes with the keyframe cursor under the pointer passed");
  return 0;
}
