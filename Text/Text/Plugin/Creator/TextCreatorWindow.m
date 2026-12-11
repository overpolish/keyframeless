/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorWindow.h"

@import PluginHost;

#import "TextCreatorView.h"
#import "TextParameters.h"
#import "TextTemplateWrite.h"

static NSString *const TextCreatorContentID = @"TextCreatorContent";

// Puts the Creator into the host's window. The host's parent view can sit at
// an offset inside a correctly sized superview, so the content fills the
// superview instead (Legacy's KKPlugin+CustomViews.m); old content goes first.
static void TextFillWindow(NSView *parentView, NSView *content) {
  NSView *host = parentView.superview ?: parentView;
  for (NSView *view in [host.subviews copy])
    if ([view.identifier isEqualToString:TextCreatorContentID]) [view removeFromSuperview];
  content.identifier = TextCreatorContentID;
  content.translatesAutoresizingMaskIntoConstraints = NO;
  [host addSubview:content];
  [NSLayoutConstraint activateConstraints:@[
    [content.leadingAnchor constraintEqualToAnchor:host.leadingAnchor],
    [content.trailingAnchor constraintEqualToAnchor:host.trailingAnchor],
    [content.topAnchor constraintEqualToAnchor:host.topAnchor],
    [content.bottomAnchor constraintEqualToAnchor:host.bottomAnchor],
  ]];
}

static BOOL TextApply(id<PROAPIAccessing> manager, id sender, TextTemplate *style, NSString *undoName) {
  return KFHostEdit(manager, sender, undoName, ^BOOL(CMTime time) {
    return TextWriteTemplate(style, manager, time);
  });
}

void TextOpenCreator(id<PROAPIAccessing> manager, id sender) {
  __block TextCreatorModel *model = nil;
  __block NSString *text = nil;
  __block double size = 100;
  KFInHostAction(manager, sender, ^BOOL(CMTime time) {
    id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
    int number = 0;
    [get getIntValue:&number fromParameter:TextParameterTemplate atTime:time];
    [get getStringParameterValue:&text fromParameter:TextParameterString];
    [get getFloatValue:&size fromParameter:TextParameterSize atTime:time];
    TextTemplate *source = [[TextTemplateLibrary shared] templateWithNumber:number];
    NSString *name = source ? [source.name stringByAppendingString:@" Copy"] : @"My Template";
    TextTemplate *clip = TextTemplateOfClip(manager, time, @"creator", 0, name);
    if (clip) model = [[TextCreatorModel alloc] initWithTemplate:clip];
    id<FxRemoteWindowAPI> windows = [manager apiForProtocol:@protocol(FxRemoteWindowAPI)];
    if (!model || !windows) return NO;
    __weak id<PROAPIAccessing> weakManager = manager;
    [windows remoteWindowOfSize:TextCreatorWindowSize
                          reply:^(FxXPView *parentView, NSError *error) {
                            if (!parentView) return;
                            dispatch_async(dispatch_get_main_queue(), ^{
                              TextCreatorView *view = [[TextCreatorView alloc] initWithModel:model
                                                                                  sampleText:text ?: @""
                                                                                    typeSize:size];
                              __weak TextCreatorView *weakView = view;
                              view.onApply = ^(TextTemplate *style) {
                                id<PROAPIAccessing> strongManager = weakManager;
                                BOOL applied = strongManager && TextApply(strongManager, weakView, style, @"Apply Look");
                                [weakView showStatus:applied ? @"Applied to the clip." : @"The clip could not be changed."];
                              };
                              view.onSave = ^(TextTemplate *style) {
                                NSError *saveError = nil;
                                if (![[TextTemplateLibrary shared] saveTemplate:style error:&saveError]) {
                                  [weakView showStatus:saveError.localizedDescription ?: @"The template could not be saved."];
                                  return;
                                }
                                id<PROAPIAccessing> strongManager = weakManager;
                                BOOL applied = strongManager && TextApply(strongManager, weakView, style, @"Apply Template");
                                [weakView showStatus:[NSString stringWithFormat:applied ? @"Saved “%@” and applied it."
                                                                                        : @"Saved “%@”.",
                                                                                style.name]];
                              };
                              TextFillWindow(parentView, view);
                            });
                          }];
    return YES;
  });
}
