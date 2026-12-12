/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// The text area reports edits but not text set from outside, keeps the
// consumer's styling over its own, knows when it is being typed in, and
// draws its caret and selections in the host's colours.
#import <AppKit/AppKit.h>
#import <assert.h>
#import <stdio.h>

#import "ICTextArea.h"
#import "InspectorTokens.h"

int main(void) {
  @autoreleasepool {
    [NSApplication sharedApplication];
    ICTextArea *area = [[ICTextArea alloc] initWithVisibleLines:3];
    assert(NSHeight(area.frame) > 3 * 12);
    __block NSUInteger reports = 0;
    __block NSString *reported = nil;
    area.onChange = ^(NSString *text) {
      ++reports;
      reported = text;
    };
    area.string = @"Hello";
    assert(reports == 0 && [area.string isEqualToString:@"Hello"]);
    NSMutableAttributedString *styled = [[NSMutableAttributedString alloc] initWithString:@"Hi there"];
    [styled addAttribute:NSForegroundColorAttributeName value:NSColor.redColor range:NSMakeRange(3, 5)];
    [area showAttributedString:styled];
    NSTextStorage *storage = area.textView.textStorage;
    assert(reports == 0 && [[storage attribute:NSForegroundColorAttributeName atIndex:4 effectiveRange:NULL] isEqual:NSColor.redColor]);
    assert([[storage attribute:NSFontAttributeName atIndex:0 effectiveRange:NULL] isEqual:ICTextAreaAttributes()[NSFontAttributeName]]);
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 300, 100)
                                                   styleMask:NSWindowStyleMaskTitled
                                                     backing:NSBackingStoreBuffered
                                                       defer:YES];
    [window.contentView addSubview:area];
    assert(!area.editing && [window makeFirstResponder:area.textView] && area.editing);
    [area.textView insertText:@"!" replacementRange:NSMakeRange(8, 0)];
    assert(reports == 1 && [reported isEqualToString:@"Hi there!"]);
    assert([area.textView.insertionPointColor isEqual:ICInspectorTokens.accentMatchingHost]);
    [window makeFirstResponder:nil];
    assert(!area.editing);
  }
  puts("TextAreaTests: edits reported, outside text silent, styling kept, editing state and host colours passed");
  return 0;
}
