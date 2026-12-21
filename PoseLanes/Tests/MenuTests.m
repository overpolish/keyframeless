/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The keypose menu: In and Out offered where they apply, with icons, the
// keypose's settings checked, each choice changing the keypose and named for its undo
// step; and the diamond's halves for each setting.
#import <assert.h>
#import <stdio.h>

@import PoseLanes;

static NSString *chosenName;
static KFPose *_Nullable (^chosenChange)(KFPose *);

static NSMenu *Menu(KFPose *keypose, BOOL first, BOOL isSwitch) {
  return KFKeyposeMenu(keypose, first, isSwitch, ^(NSString *undoName, KFPose *_Nullable (^change)(KFPose *)) {
    chosenName = undoName;
    chosenChange = change;
  });
}

static NSMenuItem *Item(NSMenu *menu, NSString *title) {
  NSInteger index = [menu indexOfItemWithTitle:title];
  assert(index >= 0);
  return menu.itemArray[(NSUInteger)index];
}

static NSArray<NSString *> *Checked(NSMenu *menu) {
  NSMutableArray<NSString *> *titles = [NSMutableArray array];
  for (NSMenuItem *item in menu.itemArray)
    if (item.state == NSControlStateValueOn) [titles addObject:item.title];
  return titles;
}

// Chooses `title`, which must be enabled, and returns what it makes of
// `keypose`, after checking its undo step's name.
static KFPose *Choose(NSMenu *menu, NSString *title, KFPose *keypose, NSString *undoName) {
  NSMenuItem *item = Item(menu, title);
  assert(item.enabled);
  chosenName = nil;
  [menu performActionForItemAtIndex:[menu indexOfItem:item]];
  assert([chosenName isEqualToString:undoName]);
  return chosenChange(keypose);
}

// Whether `item` shows an icon before its title, drawn into the title as
// Final Cut Pro shows no menu item images, and keeps its plain title.
static BOOL HasIcon(NSMenuItem *item) {
  NSAttributedString *shown = item.attributedTitle;
  return shown.length && [shown containsAttachmentsInRange:NSMakeRange(0, 1)] && ![item.title containsString:@"\uFFFC"];
}

static KFPose *WithDuration(KFPose *keypose, double seconds) {
  return [keypose poseByReplacingTiming:[keypose.timing timingByReplacingDuration:seconds]];
}

// In is greyed out on a first keypose and a switch's, and Out left out for a
// switch; a keypose's curve, length, motion and steps are checked, and a
// length set elsewhere shows as Custom.
static void testMenuOffersWhatApplies(void) {
  KFPose *keypose = [KFPose keyposeWithValues:@[ @1 ]];
  NSMenu *menu = Menu(keypose, NO, NO);
  assert(menu.numberOfItems == 2 && Item(menu, @"In").enabled && Item(menu, @"Out").enabled);
  NSMenu *in = Item(menu, @"In").submenu, *out = Item(menu, @"Out").submenu;
  assert([Checked(in) isEqualToArray:(@[ @"Smooth", @"Medium" ])] && [in indexOfItemWithTitle:@"Custom"] < 0);
  assert([Checked(out) isEqualToArray:@[ @"None" ]] && !Item(out, @"Amount").enabled && !Item(out, @"Speed").enabled);
  // Every curve, length and motion leads with its icon, Custom included;
  // amount and speed steps are words alone.
  for (NSMenuItem *item in [in.itemArray arrayByAddingObjectsFromArray:[out.itemArray subarrayWithRange:NSMakeRange(0, 4)]])
    assert(item.separatorItem || HasIcon(item));
  assert(!HasIcon(Item(Item(out, @"Amount").submenu, @"Strong")));
  assert(!Item(Menu(keypose, YES, NO), @"In").enabled);
  NSMenu *toggle = Menu(keypose, NO, YES);
  assert(!Item(toggle, @"In").enabled && [toggle indexOfItemWithTitle:@"Out"] < 0);
  KFPose *custom = [WithDuration(keypose, 0.8) poseByReplacingEasing:MTEasingSpring];
  in = Item(Menu(custom, NO, NO), @"In").submenu;
  assert([Checked(in) isEqualToArray:(@[ @"Spring", @"Custom" ])] && !Item(in, @"Custom").enabled);
  assert([Item(in, @"Custom").attributedTitle.string hasSuffix:@"0.8 s"] && HasIcon(Item(in, @"Custom")));
  in = Item(Menu(WithDuration(keypose, 0), NO, NO), @"In").submenu;
  assert([Checked(in) isEqualToArray:@[ @"Cut" ]]);
  KFPose *moving = [[keypose poseByReplacingAddedMotion:MTAddedMotionWiggle]
      poseByReplacingTiming:[[keypose.timing timingByReplacingAmount:2] timingByReplacingSpeed:0.5]];
  out = Item(Menu(moving, NO, NO), @"Out").submenu;
  assert([Checked(out) isEqualToArray:@[ @"Wiggle" ]] && Item(out, @"Amount").enabled);
  assert([Checked(Item(out, @"Amount").submenu) isEqualToArray:@[ @"Strong" ]]);
  assert([Checked(Item(out, @"Speed").submenu) isEqualToArray:@[ @"Slow" ]]);
}

// Each choice changes only its own setting; a curve chosen on a cut takes the
// medium length to curve over.
static void testChoicesChangeTheKeypose(void) {
  KFPose *keypose = [[KFPose keyposeWithValues:@[ @1 ]] poseByReplacingAddedMotion:MTAddedMotionWave];
  NSMenu *menu = Menu(keypose, NO, NO);
  NSMenu *in = Item(menu, @"In").submenu, *out = Item(menu, @"Out").submenu;
  KFPose *slow = Choose(in, @"Slow", keypose, @"Set In");
  assert(slow.timing.duration == 1 && slow.easing == MTEasingSmooth && slow.addedMotion == MTAddedMotionWave);
  assert(Choose(in, @"Quick", keypose, @"Set In").timing.duration == 0.25);
  assert(Choose(in, @"Cut", keypose, @"Set In").timing.duration == 0);
  KFPose *slowStart = Choose(in, @"Slow Start", keypose, @"Set In");
  assert(slowStart.easing == MTEasingEaseIn && slowStart.timing.duration == 0.5);
  assert(Choose(in, @"Slow End", WithDuration(keypose, 1), @"Set In").timing.duration == 1);
  KFPose *bounce = Choose(in, @"Bounce", WithDuration(keypose, 0), @"Set In");
  assert(bounce.easing == MTEasingBounce && bounce.timing.duration == 0.5);
  KFPose *handheld = Choose(out, @"Handheld", keypose, @"Set Out");
  assert(handheld.addedMotion == MTAddedMotionHandheld && handheld.timing.duration == 0.5);
  assert(Choose(out, @"None", keypose, @"Set Out").addedMotion == MTAddedMotionNone);
  KFPose *strong = Choose(Item(out, @"Amount").submenu, @"Strong", keypose, @"Set Out");
  assert(strong.timing.amount == 2 && strong.timing.speed == 1 && strong.addedMotion == MTAddedMotionWave);
  assert(Choose(Item(out, @"Speed").submenu, @"Fast", keypose, @"Set Out").timing.speed == 2);
}

// Halves: none before the first keypose, then the curve's shape, square for a
// cut or a switch; square for a plain hold, the motion's shape for one.
static void testEdgesShowTheTiming(void) {
  KFPose *keypose = [KFPose keyposeWithValues:@[ @1 ]];
  ICKeyframeEdge arrival, departure;
  KFKeyposeEdges(keypose, NO, NO, &arrival, &departure);
  assert(arrival == ICKeyframeEdgeRound && departure == ICKeyframeEdgeSquare);
  KFKeyposeEdges(keypose, YES, NO, &arrival, &departure);
  assert(arrival == ICKeyframeEdgePoint);
  const struct {
    MTEasing easing;
    ICKeyframeEdge edge;
  } curves[] = {{MTEasingLinear, ICKeyframeEdgePoint}, {MTEasingEaseIn, ICKeyframeEdgeRound}, {MTEasingEaseOut, ICKeyframeEdgeRound},
                {MTEasingSpring, ICKeyframeEdgeSpring}, {MTEasingBounce, ICKeyframeEdgeBounce}};
  for (size_t i = 0; i < sizeof curves / sizeof curves[0]; ++i) {
    KFKeyposeEdges([keypose poseByReplacingEasing:curves[i].easing], NO, NO, &arrival, &departure);
    assert(arrival == curves[i].edge);
  }
  KFKeyposeEdges(WithDuration(keypose, 0), NO, NO, &arrival, &departure);
  assert(arrival == ICKeyframeEdgeSquare);
  const struct {
    MTAddedMotion motion;
    ICKeyframeEdge edge;
  } motions[] = {{MTAddedMotionWave, ICKeyframeEdgeWave}, {MTAddedMotionWiggle, ICKeyframeEdgeWiggle}, {MTAddedMotionHandheld, ICKeyframeEdgeHandheld}};
  for (size_t i = 0; i < sizeof motions / sizeof motions[0]; ++i) {
    KFKeyposeEdges([keypose poseByReplacingAddedMotion:motions[i].motion], NO, NO, &arrival, &departure);
    assert(departure == motions[i].edge);
  }
  KFKeyposeEdges([keypose poseByReplacingAddedMotion:MTAddedMotionWave], NO, YES, &arrival, &departure);
  assert(arrival == ICKeyframeEdgeSquare && departure == ICKeyframeEdgeSquare);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testMenuOffersWhatApplies();
    testChoicesChangeTheKeypose();
    testEdgesShowTheTiming();
  }
  puts("MenuTests: In and Out offered where they apply with the keypose's settings checked, choices changing the keypose, diamond halves passed");
  return 0;
}
