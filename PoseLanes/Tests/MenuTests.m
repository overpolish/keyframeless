/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The keypose menu: In and Out offered where they apply, with icons, the
// keypose's settings checked, each choice changing the keypose and named for
// its undo step, the menu staying open and following each choice, Randomize
// drawing other phases; and the diamond's halves for each setting.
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

// Whether `item` is drawn by a view that keeps the menu open.
static BOOL KeepsOpen(NSMenuItem *item) {
  return [item.view isKindOfClass:ICMenuToggleView.class];
}

// Whether `item` shows an icon before its title, drawn by its view as Final
// Cut Pro shows no menu item images.
static BOOL HasIcon(NSMenuItem *item) {
  return KeepsOpen(item) && ((ICMenuToggleView *)item.view).icon != nil;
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
  assert([Checked(in) isEqualToArray:(@[ @"Ease Both", @"Medium" ])] && [in indexOfItemWithTitle:@"Custom"] < 0);
  // Cut is the first type of move, and the lengths follow.
  assert([[in.itemArray valueForKey:@"title"] isEqualToArray:(@[ @"Cut", @"Ease Both", @"Ease In", @"Ease Out", @"Linear", @"Spring", @"Bounce", @"", @"Quick", @"Medium", @"Slow", @"", @"Strength" ])]);
  assert([Checked(out) isEqualToArray:@[ @"None" ]] && !Item(out, @"Amount").enabled && !Item(out, @"Speed").enabled);
  // Every curve, length and motion leads with its icon, Custom included;
  // amount and speed steps are words alone.
  for (NSMenuItem *item in [in.itemArray arrayByAddingObjectsFromArray:[out.itemArray subarrayWithRange:NSMakeRange(0, 4)]])
    assert(item.separatorItem || item.submenu || HasIcon(item));
  assert(!HasIcon(Item(Item(out, @"Amount").submenu, @"Strong")));
  assert(!Item(Menu(keypose, YES, NO), @"In").enabled);
  NSMenu *toggle = Menu(keypose, NO, YES);
  assert(!Item(toggle, @"In").enabled && [toggle indexOfItemWithTitle:@"Out"] < 0);
  KFPose *custom = [WithDuration(keypose, 0.8) poseByReplacingEasing:MTEasingSpring];
  in = Item(Menu(custom, NO, NO), @"In").submenu;
  assert([Checked(in) isEqualToArray:(@[ @"Spring", @"Custom" ])] && !Item(in, @"Custom").enabled);
  assert([((ICMenuToggleView *)Item(in, @"Custom").view).detail isEqualToString:@"0.8 s"] && HasIcon(Item(in, @"Custom")));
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
  // Ease Out leaves the keypose before slowly; Ease In slows into this one.
  KFPose *easeOut = Choose(in, @"Ease Out", keypose, @"Set In");
  assert(easeOut.easing == MTEasingSlowStart && easeOut.timing.duration == 0.5);
  KFPose *easeIn = Choose(in, @"Ease In", WithDuration(keypose, 1), @"Set In");
  assert(easeIn.easing == MTEasingSlowEnd && easeIn.timing.duration == 1);
  KFPose *bounce = Choose(in, @"Bounce", WithDuration(keypose, 0), @"Set In");
  assert(bounce.easing == MTEasingBounce && bounce.timing.duration == 0.5);

  KFPose *handheld = Choose(out, @"Handheld", keypose, @"Set Out");
  assert(handheld.addedMotion == MTAddedMotionHandheld && handheld.timing.duration == 0.5);
  KFPose *strong = Choose(Item(out, @"Amount").submenu, @"Strong", keypose, @"Set Out");
  assert(strong.timing.amount == 2 && strong.timing.speed == 1 && strong.addedMotion == MTAddedMotionWave);
  assert(Choose(Item(out, @"Amount").submenu, @"Subtle", keypose, @"Set Out").timing.amount == 0.4);
  assert(Choose(Item(out, @"Speed").submenu, @"Fast", keypose, @"Set Out").timing.speed == 2);
  assert(Choose(out, @"None", keypose, @"Set Out").addedMotion == MTAddedMotionNone);
}

// Every choice keeps the menu open, and the menu follows each one: its
// checkmarks move, Amount, Speed and Randomize light up once there is
// motion, and Randomize draws a new seed each press, the same however often
// that press's change is applied.
static void testMenuStaysOpenAndFollows(void) {
  KFPose *keypose = [KFPose keyposeWithValues:@[ @1 ]];
  NSMenu *menu = Menu(keypose, NO, NO);
  NSMenu *in = Item(menu, @"In").submenu, *out = Item(menu, @"Out").submenu;
  NSMenu *amounts = Item(out, @"Amount").submenu;
  for (NSMenu *submenu in @[ in, out, amounts, Item(out, @"Speed").submenu ])
    for (NSMenuItem *item in submenu.itemArray)
      assert(item.separatorItem || item.submenu || KeepsOpen(item));
  Choose(in, @"Slow", keypose, @"Set In");
  Choose(in, @"Linear", keypose, @"Set In");
  assert([Checked(in) isEqualToArray:(@[ @"Linear", @"Slow" ])]);
  // Linear has no strength; a cut has neither length nor strength, and a
  // curve chosen on one brings the move back at the medium length.
  assert(!Item(in, @"Strength").enabled);
  Choose(in, @"Cut", keypose, @"Set In");
  assert([Checked(in) isEqualToArray:@[ @"Cut" ]] && !Item(in, @"Quick").enabled && !Item(in, @"Strength").enabled);
  KFPose *spring = Choose(in, @"Spring", keypose, @"Set In");
  assert(spring.easing == MTEasingSpring && spring.timing.duration == 0.5 && Item(in, @"Medium").enabled && Item(in, @"Strength").enabled);
  assert(!Item(out, @"Randomize").enabled && !Item(out, @"Amount").enabled);
  Choose(out, @"Wave", keypose, @"Set Out");
  assert([Checked(out) isEqualToArray:@[ @"Wave" ]] && Item(out, @"Amount").enabled && Item(out, @"Randomize").enabled);
  assert(((NSControl *)Item(out, @"Randomize").view).enabled);
  Choose(amounts, @"Strong", keypose, @"Set Out");
  assert([Checked(amounts) isEqualToArray:@[ @"Strong" ]]);
  uint32_t seed = Choose(out, @"Randomize", keypose, @"Randomize Out").timing.seed;
  assert(seed != keypose.timing.seed && chosenChange(keypose).timing.seed == seed);
  assert(Choose(out, @"Randomize", keypose, @"Randomize Out").timing.seed != seed);
  Choose(out, @"None", keypose, @"Set Out");
  assert(!Item(out, @"Amount").enabled && !Item(out, @"Randomize").enabled);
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
  } curves[] = {{MTEasingLinear, ICKeyframeEdgePoint}, {MTEasingSlowStart, ICKeyframeEdgeRound}, {MTEasingSlowEnd, ICKeyframeEdgeRound},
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

// Strength sets how strongly the curve eases: Gentle, Normal, and a third
// named Overshoot for the eases and Strong for Spring and Bounce, renamed as
// the curve changes with the menu open.
static void testStrengthFollowsTheCurve(void) {
  KFPose *keypose = [KFPose keyposeWithValues:@[ @1 ]];
  NSMenu *in = Item(Menu(keypose, NO, NO), @"In").submenu;
  NSMenu *strengths = Item(in, @"Strength").submenu;
  assert([[strengths.itemArray valueForKey:@"title"] isEqualToArray:(@[ @"Gentle", @"Normal", @"Overshoot" ])]);
  assert([Checked(strengths) isEqualToArray:@[ @"Normal" ]] && Item(in, @"Strength").enabled);
  KFPose *overshoot = Choose(strengths, @"Overshoot", keypose, @"Set In");
  assert(overshoot.easingStrength == MTEasingStrengthStrong && overshoot.easing == MTEasingSmooth && overshoot.timing.duration == 0.5);
  assert(Choose(strengths, @"Gentle", keypose, @"Set In").easingStrength == MTEasingStrengthGentle);
  Choose(in, @"Bounce", keypose, @"Set In");
  assert([strengths.itemArray[2].title isEqualToString:@"Strong"] && [Checked(strengths) isEqualToArray:@[ @"Gentle" ]]);
  Choose(in, @"Ease In", keypose, @"Set In");
  assert([strengths.itemArray[2].title isEqualToString:@"Overshoot"]);
  // A strength is kept with the keypose and restored from it.
  KFPose *strong = [keypose poseByReplacingEasingStrength:MTEasingStrengthStrong];
  NSData *data = [NSKeyedArchiver archivedDataWithRootObject:strong requiringSecureCoding:YES error:nil];
  KFPose *read = [NSKeyedUnarchiver unarchivedObjectOfClass:KFPose.class fromData:data error:nil];
  assert(read.easingStrength == MTEasingStrengthStrong && [read isEqual:strong] && ![read isEqual:keypose]);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testMenuOffersWhatApplies();
    testChoicesChangeTheKeypose();
    testMenuStaysOpenAndFollows();
    testStrengthFollowsTheCurve();
    testEdgesShowTheTiming();
  }
  puts("MenuTests: In and Out offered where they apply with the keypose's settings checked, choices changing the keypose, the menu staying open and following them, strengths, diamond halves passed");
  return 0;
}
