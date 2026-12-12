/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#pragma once
#import <AppKit/AppKit.h>

#import "ICFontCatalog.h"
#import "ICPopUpButton.h"

NS_ASSUME_NONNULL_BEGIN

// An inspector row that picks a font with two pop-ups: the family, then the
// face within it, such as Bold or Italic. Each menu item is drawn in its own
// face. The row stores and reports a face by its PostScript name and leaves
// reading and writing the value to the plugin.
@interface ICFontRow : NSView
- (instancetype)initWithLabel:(NSString *)label catalog:(ICFontCatalog *)catalog;
@property(nonatomic, readonly) NSTextField *titleLabel;
@property(nonatomic, readonly) ICPopUpButton *familyMenu;
@property(nonatomic, readonly) ICPopUpButton *styleMenu;
// The fonts the menus offer. Changing it shows the current face again, as
// missing if the new catalog does not hold it.
@property(nonatomic, strong) ICFontCatalog *catalog;
// The face shown, as a PostScript name. A name the catalog does not hold is
// shown as missing, with no faces to choose until a family is picked.
@property(nonatomic, copy, nullable) NSString *fontName;
@property(nonatomic, getter=isEnabled) BOOL enabled;
// True while either menu is open or delivering its choice, when a refresh
// from the host must not replace what the user is picking.
@property(nonatomic, readonly) BOOL interacting;
// Called with the face the user picked. Changing family picks the face of
// the new family nearest to the current one.
@property(nonatomic, copy, nullable) void (^onFontChange)(NSString *postScriptName);
@end

NS_ASSUME_NONNULL_END
