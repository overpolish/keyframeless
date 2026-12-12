/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The search field has no focus ring, and once focused its editor draws the
// caret in the host's accent and selections in its selection colour.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICSearchField.h"
#import "InspectorTokens.h"

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    ICSearchField *field = [[ICSearchField alloc] initWithFrame:NSMakeRect(0, 0, 160, 20)];
    assert(field.focusRingType == NSFocusRingTypeNone && field.controlSize == NSControlSizeSmall);
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 200, 40)
                                                   styleMask:NSWindowStyleMaskTitled
                                                     backing:NSBackingStoreBuffered
                                                       defer:YES];
    [window.contentView addSubview:field];
    assert([window makeFirstResponder:field]);
    NSTextView *editor = (NSTextView *)field.currentEditor;
    assert([editor isKindOfClass:NSTextView.class]);
    assert([editor.insertionPointColor isEqual:ICInspectorTokens.accentMatchingHost]);
    assert([editor.selectedTextAttributes[NSBackgroundColorAttributeName] isEqual:ICInspectorTokens.selectionColor]);
  }
  puts("SearchFieldTests: no focus ring, accent caret and selection passed");
  return 0;
}
