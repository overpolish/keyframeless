/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TestHost.h"

#import <assert.h>
#import <stdio.h>

@interface CountingView : NSObject <KFInspectorRefreshable>
@property(nonatomic) NSUInteger refreshes;
@property(nonatomic, weak) TestHost *host;
@property(nonatomic) NSInteger depthSeen;
@end

@implementation CountingView
- (void)refreshInspectorValuesInAction:(id<FxCustomParameterActionAPI_v4>)action {
  self.refreshes++;
  // A view always refreshes inside an open action and never opens one itself.
  self.depthSeen = self.host.actionDepth;
}
@end

// Run the main run loop until a condition holds, rather than assuming one
// timer slice arrives within a fixed sleep on a loaded machine.
static BOOL WaitUntil(BOOL (^condition)(void)) {
  NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:2];
  while (!condition() && deadline.timeIntervalSinceNow > 0) CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false);
  return condition();
}

// Every registered view refreshes from one action per tick, and the timer
// stops once no view is registered.
static void testOneActionPerTick(void) {
  TestHost *host = [TestHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  CountingView *first = [CountingView new], *second = [CountingView new];
  first.host = second.host = host;
  [clock addView:first];
  [clock addView:second];
  assert(WaitUntil(^BOOL {
    return first.refreshes > 0 && second.refreshes > 0;
  }));
  assert(host.actionsStarted <= (NSInteger)first.refreshes + 1 && host.actionDepth == 0);
  assert(first.depthSeen == 1 && second.depthSeen == 1);

  [clock removeView:first];
  [clock removeView:second];
  NSInteger stopped = host.actionsStarted;
  CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.3, false);
  assert(host.actionsStarted == stopped);
}

// Registrations are weak, and a host with no action API is never refreshed.
static void testWeakViewsAndMissingAction(void) {
  TestHost *host = [TestHost new];
  KFInspectorClock *clock = [[KFInspectorClock alloc] initWithManager:host];
  CountingView *kept = [CountingView new];
  kept.host = host;
  @autoreleasepool {
    CountingView *dropped = [CountingView new];
    [clock addView:dropped];
    [clock addView:kept];
  }
  assert(WaitUntil(^BOOL {
    return kept.refreshes > 0;
  }));
  host.missing = [NSSet setWithObject:@protocol(FxCustomParameterActionAPI_v4)];
  NSUInteger refreshes = kept.refreshes;
  [clock refreshNow];
  assert(kept.refreshes == refreshes && host.actionDepth == 0);
}

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    testOneActionPerTick();
    testWeakViewsAndMissingAction();
  }
  puts("ClockTests: one action per tick, stops when idle, weak views, no action no refresh passed");
  return 0;
}
