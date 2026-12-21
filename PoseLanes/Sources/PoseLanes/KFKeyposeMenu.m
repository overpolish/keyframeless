/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFKeyposeMenu.h"

const double KFTransitionQuick = 0.25, KFTransitionMedium = 0.5, KFTransitionSlow = 1;

// Added Motion's amount and speed steps, as multiples of MotionTiming's own.
static const double KFMotionLow = 0.5, KFMotionMedium = 1, KFMotionHigh = 2;

// An item's target, which the item keeps through its represented object, as a
// menu item holds its target weakly.
@interface KFKeyposeMenuAction : NSObject
@property(nonatomic, copy) NSString *undoName;
@property(nonatomic, copy) KFPose *_Nullable (^change)(KFPose *keypose);
@property(nonatomic, copy) KFKeyposeMenuChoice onChoice;
@end

@implementation KFKeyposeMenuAction
- (void)choose:(NSMenuItem *)__unused item {
  self.onChoice(self.undoName, self.change);
}
@end

static BOOL KFSame(double a, double b) {
  return fabs(a - b) < 1e-6;
}

static NSString *KFSeconds(double seconds) {
  return [NSString stringWithFormat:@"%g s", round(seconds * 100) / 100];
}

// No icon for an item.
static const ICSpeedIcon KFNoIcon = (ICSpeedIcon)-1;

// Leads the item's title with `icon` and shows `detail` in the secondary
// colour at the menu's right. The icon is drawn into the title, as Final Cut
// Pro does not show a plug-in's menu item images (ICMenuIconTitle). The plain
// title, which setting the attributed one replaces, is set back for lookups
// and accessibility; the attributed one still shows.
static void KFDecorate(NSMenuItem *item, ICSpeedIcon icon, NSString *_Nullable detail) {
  NSString *title = item.title;
  NSDictionary *font = @{NSFontAttributeName : [NSFont menuFontOfSize:0]};
  NSMutableAttributedString *text = icon == KFNoIcon ? [[NSMutableAttributedString alloc] initWithString:title attributes:font]
                                                     : [ICMenuIconTitle(ICSpeedIconImage(icon), title) mutableCopy];
  if (detail) {
    NSMutableParagraphStyle *style = [[NSMutableParagraphStyle alloc] init];
    style.tabStops = @[ [[NSTextTab alloc] initWithTextAlignment:NSTextAlignmentRight location:130 options:@{}] ];
    [text addAttribute:NSParagraphStyleAttributeName value:style range:NSMakeRange(0, text.length)];
    NSMutableDictionary *secondary = [font mutableCopy];
    secondary[NSForegroundColorAttributeName] = NSColor.secondaryLabelColor;
    secondary[NSParagraphStyleAttributeName] = style;
    [text appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\t" stringByAppendingString:detail] attributes:secondary]];
  }
  item.attributedTitle = text;
  item.title = title;
}

static NSMenuItem *KFChoice(NSString *title, ICSpeedIcon icon, BOOL checked, NSString *undoName,
                            KFPose *_Nullable (^change)(KFPose *keypose), KFKeyposeMenuChoice onChoice) {
  KFKeyposeMenuAction *action = [[KFKeyposeMenuAction alloc] init];
  action.undoName = undoName;
  action.change = change;
  action.onChoice = onChoice;
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:@selector(choose:) keyEquivalent:@""];
  item.target = action;
  item.representedObject = action;
  item.state = checked ? NSControlStateValueOn : NSControlStateValueOff;
  if (icon != KFNoIcon) KFDecorate(item, icon, nil);
  return item;
}

static NSMenuItem *KFSubmenuItem(NSString *title, NSMenu *submenu, BOOL enabled) {
  NSMenuItem *item = [[NSMenuItem alloc] initWithTitle:title action:nil keyEquivalent:@""];
  submenu.title = title;
  submenu.autoenablesItems = NO;
  item.submenu = submenu;
  item.enabled = enabled;
  return item;
}

static NSMenu *KFInMenu(KFPose *keypose, KFKeyposeMenuChoice onChoice) {
  NSMenu *menu = [[NSMenu alloc] init];
  double duration = keypose.timing.duration;
  static const struct {
    const char *title;
    MTEasing easing;
    ICSpeedIcon icon;
  } curves[] = {{"Smooth", MTEasingSmooth, ICSpeedIconEaseBoth},     {"Linear", MTEasingLinear, ICSpeedIconLinear},
                {"Slow Start", MTEasingEaseIn, ICSpeedIconSlowStart}, {"Slow End", MTEasingEaseOut, ICSpeedIconEaseIn},
                {"Spring", MTEasingSpring, ICSpeedIconSpring},       {"Bounce", MTEasingBounce, ICSpeedIconBounce}};
  for (size_t i = 0; i < sizeof curves / sizeof curves[0]; ++i) {
    MTEasing easing = curves[i].easing;
    // A curve chosen on a cut needs a length to curve over.
    [menu addItem:KFChoice(@(curves[i].title), curves[i].icon, duration > 0 && keypose.easing == easing, @"Set In", ^KFPose *(KFPose *pose) {
            KFPose *eased = [pose poseByReplacingEasing:easing];
            return pose.timing.duration > 0 ? eased : [eased poseByReplacingTiming:[pose.timing timingByReplacingDuration:KFTransitionMedium]];
          }, onChoice)];
  }
  [menu addItem:NSMenuItem.separatorItem];
  static const struct {
    const char *title;
    double seconds;
    ICSpeedIcon icon;
  } lengths[] = {{"Quick", KFTransitionQuick, ICSpeedIconQuick},
                 {"Medium", KFTransitionMedium, ICSpeedIconMedium},
                 {"Slow", KFTransitionSlow, ICSpeedIconSlow},
                 {"Cut", 0, ICSpeedIconCut}};
  BOOL preset = NO;
  for (size_t i = 0; i < sizeof lengths / sizeof lengths[0]; ++i) {
    double seconds = lengths[i].seconds;
    BOOL on = KFSame(duration, seconds);
    preset = preset || on;
    NSMenuItem *item = KFChoice(@(lengths[i].title), lengths[i].icon, on, @"Set In", ^KFPose *(KFPose *pose) {
      return [pose poseByReplacingTiming:[pose.timing timingByReplacingDuration:seconds]];
    }, onChoice);
    [menu addItem:item];
  }
  // A length set some other way shows as it is, with the icon of the nearest
  // preset; choosing it changes nothing.
  if (!preset) {
    NSMenuItem *custom = [[NSMenuItem alloc] initWithTitle:@"Custom" action:nil keyEquivalent:@""];
    ICSpeedIcon icon = duration < (KFTransitionQuick + KFTransitionMedium) / 2 ? ICSpeedIconQuick
                       : duration < (KFTransitionMedium + KFTransitionSlow) / 2 ? ICSpeedIconMedium
                                                                                 : ICSpeedIconSlow;
    KFDecorate(custom, icon, KFSeconds(duration));
    custom.state = NSControlStateValueOn;
    custom.enabled = NO;
    [menu addItem:custom];
  }
  return menu;
}

static NSMenu *KFStepMenu(NSArray<NSString *> *titles, double current, KFPoseTiming * (^set)(KFPoseTiming *timing, double step),
                          KFKeyposeMenuChoice onChoice) {
  NSMenu *menu = [[NSMenu alloc] init];
  const double steps[] = {KFMotionLow, KFMotionMedium, KFMotionHigh};
  for (NSUInteger i = 0; i < 3; ++i) {
    double step = steps[i];
    [menu addItem:KFChoice(titles[i], KFNoIcon, KFSame(current, step), @"Set Out", ^KFPose *(KFPose *pose) {
            return [pose poseByReplacingTiming:set(pose.timing, step)];
          }, onChoice)];
  }
  return menu;
}

static NSMenu *KFOutMenu(KFPose *keypose, KFKeyposeMenuChoice onChoice) {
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
    [menu addItem:KFChoice(@(motions[i].title), motions[i].icon, keypose.addedMotion == motion, @"Set Out", ^KFPose *(KFPose *pose) {
            return [pose poseByReplacingAddedMotion:motion];
          }, onChoice)];
  }
  [menu addItem:NSMenuItem.separatorItem];
  BOOL moving = keypose.addedMotion != MTAddedMotionNone;
  [menu addItem:KFSubmenuItem(@"Amount", KFStepMenu(@[ @"Subtle", @"Medium", @"Strong" ], keypose.timing.amount, ^(KFPoseTiming *timing, double step) {
                                return [timing timingByReplacingAmount:step];
                              }, onChoice), moving)];
  [menu addItem:KFSubmenuItem(@"Speed", KFStepMenu(@[ @"Slow", @"Medium", @"Fast" ], keypose.timing.speed, ^(KFPoseTiming *timing, double step) {
                                return [timing timingByReplacingSpeed:step];
                              }, onChoice), moving)];
  return menu;
}

NSMenu *KFKeyposeMenu(KFPose *keypose, BOOL first, BOOL isSwitch, KFKeyposeMenuChoice onChoice) {
  NSMenu *menu = [[NSMenu alloc] initWithTitle:@"Keypose"];
  menu.autoenablesItems = NO;
  [menu addItem:KFSubmenuItem(@"In", KFInMenu(keypose, onChoice), !first && !isSwitch)];
  if (!isSwitch) [menu addItem:KFSubmenuItem(@"Out", KFOutMenu(keypose, onChoice), YES)];
  return menu;
}

void KFKeyposeEdges(KFPose *keypose, BOOL first, BOOL isSwitch, ICKeyframeEdge *arrival, ICKeyframeEdge *departure) {
  ICKeyframeEdge in = ICKeyframeEdgeRound;
  if (first) in = ICKeyframeEdgePoint;
  else if (isSwitch || keypose.timing.duration <= 0) in = ICKeyframeEdgeSquare;
  else if (keypose.easing == MTEasingLinear) in = ICKeyframeEdgePoint;
  else if (keypose.easing == MTEasingSpring) in = ICKeyframeEdgeSpring;
  else if (keypose.easing == MTEasingBounce) in = ICKeyframeEdgeBounce;
  ICKeyframeEdge out = ICKeyframeEdgeSquare;
  if (!isSwitch && keypose.addedMotion == MTAddedMotionWave) out = ICKeyframeEdgeWave;
  else if (!isSwitch && keypose.addedMotion == MTAddedMotionWiggle) out = ICKeyframeEdgeWiggle;
  else if (!isSwitch && keypose.addedMotion == MTAddedMotionHandheld) out = ICKeyframeEdgeHandheld;
  *arrival = in;
  *departure = out;
}
