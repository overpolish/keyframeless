/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#pragma once
#import "PluginHost.h"

// A host double for custom inspector views: the action API with its time, an
// undo API that tracks nesting, and parameter creation that records what was
// registered. Protocols named in `missing` are withheld, as a host that does
// not offer them would.
@interface TestHost : NSObject <PROAPIAccessing, FxCustomParameterActionAPI_v4, FxUndoAPI>
@property(nonatomic) CMTime time;
@property(nonatomic, copy) NSSet<Protocol *> *missing;
@property(nonatomic) NSInteger actionDepth, actionsStarted, undoDepth, undoGroups;
@property(nonatomic, copy) NSString *lastUndoName;
// Registered parameters by ID: their name, default and flags.
@property(nonatomic, strong) NSMutableDictionary<NSNumber *, NSDictionary *> *registered;
@end
