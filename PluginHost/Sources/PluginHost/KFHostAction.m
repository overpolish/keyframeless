/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#import "KFHostAction.h"

BOOL KFInHostAction(id<PROAPIAccessing> manager, id sender, BOOL (^body)(CMTime time)) {
  id<FxCustomParameterActionAPI_v4> action = [manager apiForProtocol:@protocol(FxCustomParameterActionAPI_v4)];
  if (!action) return NO;
  [action startAction:sender];
  @try {
    CMTime time = [action currentTime];
    return CMTIME_IS_NUMERIC(time) && body(time);
  } @finally {
    [action endAction:sender];
  }
}

void KFPerformHostCommand(id<PROAPIAccessing> manager, id sender, FxCommand command) {
  __weak id<PROAPIAccessing> weakManager = manager;
  __weak id weakSender = sender;
  dispatch_async(dispatch_get_main_queue(), ^{
    id<PROAPIAccessing> host = weakManager;
    id from = weakSender;
    if (!host || !from) return;
    KFInHostAction(host, from, ^BOOL(CMTime __unused time) {
      id<FxCommandAPI_v2> commands = [host apiForProtocol:@protocol(FxCommandAPI_v2)];
      return [commands performCommand:command error:NULL];
    });
  });
}

BOOL KFHostEdit(id<PROAPIAccessing> manager, id sender, NSString *undoName, BOOL (^body)(CMTime time)) {
  return KFInHostAction(manager, sender, ^BOOL(CMTime time) {
    id<FxUndoAPI> undo = [manager apiForProtocol:@protocol(FxUndoAPI)];
    BOOL grouped = [undo startUndoGroup:undoName];
    @try {
      return body(time);
    } @finally {
      if (grouped) [undo endUndoGroup];
    }
  });
}
