/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFKeyposeMenu.h"

const double KFTransitionQuick = 0.25, KFTransitionMedium = 0.5, KFTransitionSlow = 1;

// Amount steps give swings of 2, 5 and 10% of a control's range
// (KFMotionShare); speed steps half, once and twice MotionTiming's pace.
static const double KFAmounts[] = {0.4, 1, 2}, KFSpeeds[] = {0.5, 1, 2};

// The keypose as the open menu shows it, and how each item shows it: its
// checkmark and whether it is enabled. Each choice changes the keypose here
// and shows it in every item, as the menu stays open.
@interface KFKeyposeMenuModel : NSObject
@property(nonatomic) KFPose *pose;
@property(nonatomic, copy) KFKeyposeMenuChoice onChoice;
@property(nonatomic, readonly) NSMutableArray<void (^)(KFPose *pose)> *refreshers;
@end

@implementation KFKeyposeMenuModel
- (instancetype)init {
  if ((self = [super init])) _refreshers = [NSMutableArray array];
  return self;
}

- (void)refresh {
  for (void (^refresh)(KFPose *) in self.refreshers) refresh(self.pose);
}
@end

// An item's target, which the item keeps through its represented object, as a
// menu item holds its target weakly. `makeChange` gives the change a press
// makes, drawn once per press, so Randomize's seed is the same where it shows
// and where it is applied.
@interface KFKeyposeMenuAction : NSObject
@property(nonatomic) KFKeyposeMenuModel *model;
@property(nonatomic, copy) NSString *undoName;
@property(nonatomic, copy) KFPose *_Nullable (^ (^makeChange)(KFPose *keypose))(KFPose *keypose);
@end

@implementation KFKeyposeMenuAction
- (void)choose:(NSMenuItem *)__unused item {
  KFKeyposeMenuModel *model = self.model;
  KFPose *_Nullable (^change)(KFPose *) = self.makeChange(model.pose);
  KFPose *changed = change(model.pose);
  if (changed) model.pose = changed;
  [model refresh];
  model.onChoice(self.undoName, change);
}
@end

static BOOL KFSame(double a, double b) {
  return fabs(a - b) < 1e-6;
}

static NSString *KFSeconds(double seconds) {
  return [NSString stringWithFormat:@"%g s", round(seconds * 100) / 100];
}

// An item drawn by a view that keeps the menu open, its checkmark and enabled
// state following the keypose.
static NSMenuItem *KFLiveItem(KFKeyposeMenuModel *model, NSString *title, NSImage *_Nullable icon, BOOL (^checked)(KFPose *pose),
                              BOOL (^enabled)(KFPose *pose)) {
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:nil keyEquivalent:@""];
  ICMenuToggleView *view = [[ICMenuToggleView alloc] initWithMenuItem:item];
  view.icon = icon;
  item.view = view;
  __weak NSMenuItem *weakItem = item;
  void (^refresh)(KFPose *) = ^(KFPose *pose) {
    NSMenuItem *shown = weakItem;
    shown.state = checked && checked(pose) ? NSControlStateValueOn : NSControlStateValueOff;
    shown.enabled = !enabled || enabled(pose);
    ((NSControl *)shown.view).enabled = shown.enabled;
    shown.view.needsDisplay = YES;
  };
  refresh(model.pose);
  [model.refreshers addObject:refresh];
  return item;
}

static NSMenuItem *KFChoice(KFKeyposeMenuModel *model, NSString *title, NSImage *_Nullable icon, NSString *undoName,
                            BOOL (^checked)(KFPose *pose), BOOL (^enabled)(KFPose *pose),
                            KFPose *_Nullable (^ (^makeChange)(KFPose *keypose))(KFPose *keypose)) {
  NSMenuItem *item = KFLiveItem(model, title, icon, checked, enabled);
  KFKeyposeMenuAction *action = [[KFKeyposeMenuAction alloc] init];
  action.model = model;
  action.undoName = undoName;
  action.makeChange = makeChange;
  item.action = @selector(choose:);
  item.target = action;
  item.representedObject = action;
  return item;
}

// A change that is the same however often it is made.
static KFPose *_Nullable (^ (^KFFixed(KFPose *_Nullable (^change)(KFPose *)))(KFPose *))(KFPose *) {
  return ^(KFPose *__unused keypose) {
    return change;
  };
}

static BOOL (^const KFMoving)(KFPose *) = ^BOOL(KFPose *pose) {
  return pose.addedMotion != MTAddedMotionNone;
};

static NSMenuItem *KFSubmenuItem(NSString *title, NSMenu *submenu, BOOL enabled) {
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:nil keyEquivalent:@""];
  submenu.title = title;
  submenu.autoenablesItems = NO;
  item.submenu = submenu;
  item.enabled = enabled;
  return item;
}

// Whether the keypose has a move into it, not a cut.
static BOOL (^const KFMoves)(KFPose *) = ^BOOL(KFPose *pose) {
  return pose.timing.duration > 0;
};

// Gentle, Normal, and the third strength, an overshoot for the eases and
// stronger rings and rebounds for Spring and Bounce, named for what it does
// as the curve changes.
static NSMenu *KFStrengthMenu(KFKeyposeMenuModel *model) {
  NSMenu *menu = [[NSMenu alloc] init];
  const MTEasingStrength strengths[] = {MTEasingStrengthGentle, MTEasingStrengthNormal, MTEasingStrengthStrong};
  NSArray<NSString *> *titles = @[ @"Gentle", @"Normal", @"Overshoot" ];
  for (NSUInteger i = 0; i < 3; ++i) {
    MTEasingStrength strength = strengths[i];
    NSMenuItem *item = KFChoice(model, titles[i], nil, @"Set In", ^BOOL(KFPose *pose) {
      return pose.easingStrength == strength;
    }, nil, KFFixed(^KFPose *(KFPose *pose) {
      return [pose poseByReplacingEasingStrength:strength];
    }));
    if (strength == MTEasingStrengthStrong) {
      __weak NSMenuItem *weakItem = item;
      void (^rename)(KFPose *) = ^(KFPose *pose) {
        NSMenuItem *shown = weakItem;
        shown.title = pose.easing == MTEasingSpring || pose.easing == MTEasingBounce ? @"Strong" : @"Overshoot";
        shown.view.accessibilityLabel = shown.title;
        shown.view.needsDisplay = YES;
      };
      rename(model.pose);
      [model.refreshers addObject:rename];
    }
    [menu addItem:item];
  }
  return menu;
}

static NSMenu *KFInMenu(KFKeyposeMenuModel *model) {
  NSMenu *menu = [[NSMenu alloc] init];
  static const struct {
    const char *title;
    MTEasing easing;
    ICSpeedIcon icon;
  } curves[] = {{"Ease Both", MTEasingSmooth, ICSpeedIconEaseBoth},  {"Ease In", MTEasingSlowEnd, ICSpeedIconEaseIn},
                {"Ease Out", MTEasingSlowStart, ICSpeedIconEaseOut}, {"Linear", MTEasingLinear, ICSpeedIconLinear},
                {"Spring", MTEasingSpring, ICSpeedIconSpring},      {"Bounce", MTEasingBounce, ICSpeedIconBounce}};
  // Cut is the first type: no move at all, the value changing at the keypose,
  // so it has no length or strength to set. A curve chosen on a cut brings
  // the move back at the medium length.
  [menu addItem:KFChoice(model, @"Cut", ICSpeedIconImage(ICSpeedIconCut), @"Set In", ^BOOL(KFPose *pose) {
          return pose.timing.duration <= 0;
        }, nil, KFFixed(^KFPose *(KFPose *pose) {
          return [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:0]];
        }))];
  for (size_t i = 0; i < sizeof curves / sizeof curves[0]; ++i) {
    MTEasing easing = curves[i].easing;
    // A curve chosen on a cut needs a length to curve over.
    [menu addItem:KFChoice(model, @(curves[i].title), ICSpeedIconImage(curves[i].icon), @"Set In", ^BOOL(KFPose *pose) {
            return pose.timing.duration > 0 && pose.easing == easing;
          }, nil, KFFixed(^KFPose *(KFPose *pose) {
            KFPose *eased = [pose poseByReplacingEasing:easing];
            return pose.timing.duration > 0 ? eased : [eased poseByReplacingTiming:[pose.timing timingByReplacingDuration:KFTransitionMedium]];
          }))];
  }
  [menu addItem:NSMenuItem.separatorItem];
  static const struct {
    const char *title;
    double seconds;
    ICSpeedIcon icon;
  } lengths[] = {{"Quick", KFTransitionQuick, ICSpeedIconQuick},
                 {"Medium", KFTransitionMedium, ICSpeedIconMedium},
                 {"Slow", KFTransitionSlow, ICSpeedIconSlow}};
  // A cut has no length to show.
  BOOL preset = model.pose.timing.duration <= 0;
  double duration = model.pose.timing.duration;
  for (size_t i = 0; i < sizeof lengths / sizeof lengths[0]; ++i) {
    double seconds = lengths[i].seconds;
    preset = preset || KFSame(duration, seconds);
    [menu addItem:KFChoice(model, @(lengths[i].title), ICSpeedIconImage(lengths[i].icon), @"Set In", ^BOOL(KFPose *pose) {
            return KFSame(pose.timing.duration, seconds);
          }, KFMoves, KFFixed(^KFPose *(KFPose *pose) {
            return [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:seconds]];
          }))];
  }
  // A length set some other way shows as it was when the menu opened, with
  // the icon of the nearest preset; choosing it changes nothing.
  if (!preset) {
    ICSpeedIcon icon = duration < (KFTransitionQuick + KFTransitionMedium) / 2 ? ICSpeedIconQuick
                       : duration < (KFTransitionMedium + KFTransitionSlow) / 2 ? ICSpeedIconMedium
                                                                                 : ICSpeedIconSlow;
    NSMenuItem *custom = KFLiveItem(model, @"Custom", ICSpeedIconImage(icon), ^BOOL(KFPose *pose) {
      return KFSame(pose.timing.duration, duration);
    }, ^BOOL(KFPose *__unused pose) {
      return NO;
    });
    ((ICMenuToggleView *)custom.view).detail = KFSeconds(duration);
    [menu addItem:custom];
  }
  [menu addItem:NSMenuItem.separatorItem];
  NSMenuItem *strength = KFSubmenuItem(@"Strength", KFStrengthMenu(model), YES);
  __weak NSMenuItem *weakStrength = strength;
  void (^refresh)(KFPose *) = ^(KFPose *pose) {
    weakStrength.enabled = KFMoves(pose) && pose.easing != MTEasingLinear;
  };
  refresh(model.pose);
  [model.refreshers addObject:refresh];
  [menu addItem:strength];
  return menu;
}

static NSMenu *KFStepMenu(KFKeyposeMenuModel *model, NSArray<NSString *> *titles, const double *steps, BOOL amount) {
  NSMenu *menu = [[NSMenu alloc] init];
  for (NSUInteger i = 0; i < 3; ++i) {
    double step = steps[i];
    [menu addItem:KFChoice(model, titles[i], nil, @"Set Out", ^BOOL(KFPose *pose) {
            return KFSame(amount ? pose.timing.amount : pose.timing.speed, step);
          }, KFMoving, KFFixed(^KFPose *(KFPose *pose) {
            KFPoseTiming *timing = amount ? [pose.timing timingByReplacingAmount:step] : [pose.timing timingByReplacingSpeed:step];
            return [pose poseByReplacingTiming:timing];
          }))];
  }
  return menu;
}

static NSMenu *KFOutMenu(KFKeyposeMenuModel *model) {
  NSMenu *menu = [[NSMenu alloc] init];
  static const struct {
    const char *title;
    MTAddedMotion motion;
    ICSpeedIcon icon;
  } motions[] = {{"None", MTAddedMotionNone, ICSpeedIconHold},
                 {"Wave", MTAddedMotionWave, ICSpeedIconWave},
                 {"Wiggle", MTAddedMotionWiggle, ICSpeedIconWiggle},
                 {"Handheld", MTAddedMotionHandheld, ICSpeedIconHandheld}};
  for (size_t i = 0; i < sizeof motions / sizeof motions[0]; ++i) {
    MTAddedMotion motion = motions[i].motion;
    [menu addItem:KFChoice(model, @(motions[i].title), ICSpeedIconImage(motions[i].icon), @"Set Out", ^BOOL(KFPose *pose) {
            return pose.addedMotion == motion;
          }, nil, KFFixed(^KFPose *(KFPose *pose) {
            return [pose poseByReplacingAddedMotion:motion];
          }))];
  }
  [menu addItem:NSMenuItem.separatorItem];
  NSMenuItem *amount = KFSubmenuItem(@"Amount", KFStepMenu(model, @[ @"Subtle", @"Medium", @"Strong" ], KFAmounts, YES), YES);
  NSMenuItem *speed = KFSubmenuItem(@"Speed", KFStepMenu(model, @[ @"Slow", @"Medium", @"Fast" ], KFSpeeds, NO), YES);
  __weak NSMenuItem *weakAmount = amount, *weakSpeed = speed;
  void (^refresh)(KFPose *) = ^(KFPose *pose) {
    weakAmount.enabled = KFMoving(pose);
    weakSpeed.enabled = KFMoving(pose);
  };
  refresh(model.pose);
  [model.refreshers addObject:refresh];
  [menu addItem:amount];
  [menu addItem:speed];
  // A new seed each press, never the one shown.
  [menu addItem:KFChoice(model, @"Randomize", [NSImage imageWithSystemSymbolName:@"dice" accessibilityDescription:nil], @"Randomize Out",
                         nil, KFMoving, ^(KFPose *keypose) {
                           uint32_t seed;
                           do seed = arc4random();
                           while (seed == keypose.timing.seed);
                           return ^KFPose *(KFPose *pose) {
                             return [pose poseByReplacingTiming:[pose.timing timingByReplacingSeed:seed]];
                           };
                         })];
  return menu;
}

NSMenu *KFKeyposeMenu(KFPose *keypose, BOOL first, BOOL isSwitch, KFKeyposeMenuChoice onChoice) {
  KFKeyposeMenuModel *model = [[KFKeyposeMenuModel alloc] init];
  model.pose = keypose;
  model.onChoice = onChoice;
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Keypose"];
  menu.autoenablesItems = NO;
  [menu addItem:KFSubmenuItem(@"In", KFInMenu(model), !first && !isSwitch)];
  if (!isSwitch) [menu addItem:KFSubmenuItem(@"Out", KFOutMenu(model), YES)];
  return menu;
}
