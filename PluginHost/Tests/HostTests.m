/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "TestHost.h"

#import <assert.h>
#import <stdio.h>

// The body runs inside one action with the host's time, the action closes
// even when the body fails, and an edit wraps its writes in one named undo
// group.
static void testActionsWrapTheBody(void) {
  TestHost *host = [TestHost new];
  __block NSInteger depthSeen = 0;
  __block CMTime timeSeen = kCMTimeInvalid;
  assert(KFInHostAction(host, host, ^BOOL(CMTime time) {
    depthSeen = host.actionDepth;
    timeSeen = time;
    return YES;
  }));
  assert(depthSeen == 1 && CMTimeCompare(timeSeen, host.time) == 0 && host.actionDepth == 0);
  assert(!KFInHostAction(host, host, ^BOOL(CMTime time) {
    return NO;
  }));
  assert(host.actionDepth == 0 && host.undoGroups == 0);

  __block NSInteger undoSeen = 0;
  assert(KFHostEdit(host, host, @"Change Font", ^BOOL(CMTime time) {
    undoSeen = host.undoDepth;
    return host.actionDepth == 1;
  }));
  assert(undoSeen == 1 && host.undoDepth == 0 && host.undoGroups == 1 && [host.lastUndoName isEqualToString:@"Change Font"]);
}

// A throwing body still closes the undo group and the action.
static void testExceptionsCloseEverything(void) {
  TestHost *host = [TestHost new];
  @try {
    KFHostEdit(host, host, @"Change", ^BOOL(CMTime time) {
      [NSException raise:NSInternalInconsistencyException format:@"failed write"];
      return YES;
    });
    assert(NO);
  } @catch (NSException *exception) {
  }
  assert(host.actionDepth == 0 && host.undoDepth == 0);
}

// Without an action API, or with no numeric time, nothing runs; without an
// undo API the edit still runs, ungrouped.
static void testMissingHostParts(void) {
  TestHost *host = [TestHost new];
  __block BOOL ran = NO;
  BOOL (^body)(CMTime) = ^BOOL(CMTime time) {
    ran = YES;
    return YES;
  };
  host.missing = [NSSet setWithObject:@protocol(FxCustomParameterActionAPI_v4)];
  assert(!KFInHostAction(host, host, body) && !ran && host.actionsStarted == 0);
  host.missing = nil;
  host.time = kCMTimeInvalid;
  assert(!KFHostEdit(host, host, @"Change", body) && !ran && host.actionDepth == 0);
  host.time = CMTimeMake(2, 1);
  host.missing = [NSSet setWithObject:@protocol(FxUndoAPI)];
  assert(KFHostEdit(host, host, @"Change", body) && ran && host.undoGroups == 0);
}

// A custom view saves nothing and spans the inspector; a hidden string is
// saved but shows no control of its own.
static void testRegistrationFlags(void) {
  TestHost *host = [TestHost new];
  assert(KFAddCustomView((id<FxParameterCreationAPI_v5>)host, 8));
  assert(KFAddHiddenString((id<FxParameterCreationAPI_v5>)host, @"Font Name", 7, @"HelveticaNeue"));
  FxParameterFlags view = [host.registered[@8][@"flags"] unsignedIntValue];
  assert(view & kFxParameterFlag_CUSTOM_UI && view & kFxParameterFlag_USE_FULL_VIEW_WIDTH);
  assert(view & kFxParameterFlag_DONT_SAVE && view & kFxParameterFlag_NOT_ANIMATABLE);
  FxParameterFlags string = [host.registered[@7][@"flags"] unsignedIntValue];
  assert(string & kFxParameterFlag_HIDDEN && !(string & kFxParameterFlag_DONT_SAVE));
  assert([host.registered[@7][@"default"] isEqualToString:@"HelveticaNeue"]);
  assert(KFAddHiddenInt((id<FxParameterCreationAPI_v5>)host, @"Alignment", 10, 1, 0, 2));
  FxParameterFlags number = [host.registered[@10][@"flags"] unsignedIntValue];
  assert(number & kFxParameterFlag_HIDDEN && [host.registered[@10][@"default"] isEqual:@1]);
  assert([host.registered[@10][@"range"] isEqualToArray:(@[ @0, @2 ])]);
}

int main(void) {
  @autoreleasepool {
    testActionsWrapTheBody();
    testExceptionsCloseEverything();
    testMissingHostParts();
    testRegistrationFlags();
  }
  puts("HostTests: actions, undo groups, failures and registration passed");
  return 0;
}
