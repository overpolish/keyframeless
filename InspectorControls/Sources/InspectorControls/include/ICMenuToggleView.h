#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN
/// An inline menu option whose mouse action leaves the containing menu open.
/// The owner updates the menu item's state after applying its action.
@interface ICMenuToggleView : NSButton
- (instancetype)initWithMenuItem:(NSMenuItem *)item;
/// A template image drawn in the title's colour before it, as a menu item's
/// image shows; drawn by the view, as Final Cut Pro does not show a plug-in's
/// menu item images.
@property(nonatomic, nullable) NSImage *icon;
/// Words in the secondary colour at the option's right, such as a value.
@property(nonatomic, copy, nullable) NSString *detail;
@end
NS_ASSUME_NONNULL_END
