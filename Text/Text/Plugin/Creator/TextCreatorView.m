/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorView.h"

@import InspectorControls;

#import "TextCreatorPanel.h"
#import "TextPreview.h"

// The preview is shaped like a 1080p frame and zoomed until the text fills
// this share of it, since a caption-sized line is small in a whole frame. A
// clip plays its motion over a stretch this long between coming on and going
// off, or long enough to say each word at this many seconds a word.
static const CGSize TextPreviewFrame = {1920, 1080};
static const CGFloat TextPreviewFill = 0.7;
static const double TextPreviewHold = 1.2, TextPreviewWordPace = 0.4;

// The picture of the clip in the style being made, still or playing.
@interface TextCreatorPreview : NSView
@property(nonatomic, nullable) TextState *state;
// The frame the state is shown in, smaller than a whole 1080p frame when
// zoomed in on the text.
@property(nonatomic) CGSize pictureFrame;
@end

@implementation TextCreatorPreview
- (void)drawRect:(NSRect)dirtyRect {
  [[NSColor colorWithWhite:0.16 alpha:1] setFill];
  NSRectFill(self.bounds);
  if (!self.state) return;
  CGFloat scale = self.window.backingScaleFactor ?: 2;
  CGImageRef image = TextPreviewCreateImage(
      self.state, self.pictureFrame, CGSizeMake(self.bounds.size.width * scale, self.bounds.size.height * scale));
  if (!image) return;
  CGContextDrawImage(NSGraphicsContext.currentContext.CGContext, NSRectToCGRect(self.bounds), image);
  CGImageRelease(image);
}
@end

@implementation TextCreatorView {
  TextCreatorModel *_model;
  NSString *_text;
  CGFloat _size;
  TextCreatorPreview *_preview;
  NSButton *_play, *_apply, *_save;
  NSTextField *_status;
  ICFadingScrollView *_scroll;
  NSTimer *_timer;
  CFTimeInterval _playStart;
}

- (instancetype)initWithModel:(TextCreatorModel *)model sampleText:(NSString *)text typeSize:(CGFloat)size {
  if (!(self = [super initWithFrame:(NSRect){NSZeroPoint, TextCreatorWindowSize}])) return nil;
  _model = model;
  _text = text.length ? [text copy] : @"Text";
  _size = size > 0 ? size : 100;
  _preview = [[TextCreatorPreview alloc] initWithFrame:NSZeroRect];
  _preview.wantsLayer = YES;
  _preview.layer.cornerRadius = 6;
  _preview.layer.masksToBounds = YES;
  [self addSubview:_preview];
  _play = [NSButton buttonWithTitle:@"Play" target:self action:@selector(togglePlay:)];
  [self addSubview:_play];
  _apply = [NSButton buttonWithTitle:@"Apply to Clip" target:self action:@selector(apply:)];
  [self addSubview:_apply];
  _save = [NSButton buttonWithTitle:@"Save as Template" target:self action:@selector(save:)];
  _save.keyEquivalent = @"\r";
  [self addSubview:_save];
  _status = [NSTextField labelWithString:@""];
  _status.textColor = NSColor.secondaryLabelColor;
  _status.lineBreakMode = NSLineBreakByTruncatingTail;
  [self addSubview:_status];

  TextCreatorPanel *panel = [[TextCreatorPanel alloc] initWithModel:model];
  __weak TextCreatorView *weakSelf = self;
  panel.onChange = ^{
    [weakSelf refreshPreview];
  };
  _scroll = [[ICFadingScrollView alloc] initWithFrame:NSZeroRect];
  _scroll.documentView = panel;
  [self addSubview:_scroll];
  [self layOut];
  [panel scrollPoint:NSZeroPoint];
  [self refreshPreview];
  return self;
}

// The host's window can be resized, and the content is pinned to it, so the
// parts are placed again for every size: the panel at a fixed width down the
// right, the preview filling the rest at 16:9 with Play beneath it, and the
// status and buttons along the bottom.
- (void)layOut {
  NSRect bounds = self.bounds;
  CGFloat side = TextCreatorPanelWidth + 20, margin = 16, buttonHeight = 28;
  _scroll.frame = NSMakeRect(NSWidth(bounds) - side, 0, side, NSHeight(bounds));
  CGFloat left = margin, right = NSWidth(bounds) - side - margin;
  CGFloat bottomBar = margin + buttonHeight + margin, playRow = buttonHeight + 12;
  CGFloat width = MAX(right - left, 0);
  CGFloat height = MIN(width * 9 / 16, MAX(NSHeight(bounds) - margin - bottomBar - playRow, 0));
  width = height * 16 / 9;
  _preview.frame = NSMakeRect(left, NSHeight(bounds) - margin - height, width, height);
  _play.frame = NSMakeRect(left, NSMinY(_preview.frame) - playRow, 90, buttonHeight);
  _save.frame = NSMakeRect(right - 150, margin, 150, buttonHeight);
  _apply.frame = NSMakeRect(NSMinX(_save.frame) - 140, margin, 130, buttonHeight);
  _status.frame = NSMakeRect(left, margin + 4, MAX(NSMinX(_apply.frame) - left - 8, 0), 18);
}

- (void)setFrameSize:(NSSize)size {
  [super setFrameSize:size];
  [self layOut];
}

- (void)layout {
  [super layout];
  [self layOut];
}

- (void)viewDidMoveToWindow {
  [super viewDidMoveToWindow];
  if (!self.window) [self stopPlaying];
}

- (TextTemplate *)currentStyle {
  return [_model templateWithIdentifier:@"creator" number:0];
}

// The preview plays the in motion, holds, plays the out motion, and loops.
- (TextTiming)timing {
  if (!_timer) return TextTimingStill;
  TextTemplate *style = [self currentStyle];
  __block NSUInteger words = 0;
  [_text enumerateSubstringsInRange:NSMakeRange(0, _text.length)
                            options:NSStringEnumerationByWords | NSStringEnumerationSubstringNotRequired
                         usingBlock:^(NSString *__unused word, NSRange __unused range, NSRange __unused enclosing, BOOL *__unused stop) {
                           ++words;
                         }];
  // A look that follows the words being said holds long enough to say each
  // one at a speaking pace.
  double hold = style.look.followsSpeech ? MAX(TextPreviewHold, words * TextPreviewWordPace) : TextPreviewHold;
  double duration = [style.look.motion.in durationForWords:words] + hold + [style.look.motion.out durationForWords:words];
  double elapsed = fmod(NSProcessInfo.processInfo.systemUptime - _playStart, duration + 0.4);
  return (TextTiming){elapsed, duration, {YES, YES}};
}

- (void)refreshPreview {
  TextTemplate *style = [self currentStyle];
  TextState *still = TextPreviewState(style, _text, _size);
  // Zoomed on the still text, so playing the motion never changes the zoom.
  CGSize frame;
  TextState *fitted = TextPreviewFitted(still, TextPreviewFrame, TextPreviewFill, &frame);
  _preview.pictureFrame = frame;
  _preview.state = [[TextState alloc] initWithText:fitted.markup.string
                                              style:fitted.style
                                          placement:fitted.placement
                                               look:fitted.look
                                             timing:[self timing]];
  _preview.needsDisplay = YES;
}

- (void)togglePlay:(id)sender {
  if (_timer) {
    [self stopPlaying];
  } else {
    _playStart = NSProcessInfo.processInfo.systemUptime;
    __weak TextCreatorView *weakSelf = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1.0 / 30 repeats:YES block:^(NSTimer *timer) {
      [weakSelf refreshPreview];
    }];
    _play.title = @"Stop";
  }
  [self refreshPreview];
}

- (void)stopPlaying {
  [_timer invalidate];
  _timer = nil;
  _play.title = @"Play";
}

- (void)apply:(id)sender {
  if (self.onApply) self.onApply([self currentStyle]);
}

- (void)save:(id)sender {
  NSString *name = _model.name.length ? _model.name : @"Untitled";
  TextTemplate *style = [_model templateWithIdentifier:TextNewTemplateIdentifier(name) number:TextNewTemplateNumber()];
  if (self.onSave) self.onSave(style);
}

- (void)showStatus:(NSString *)status {
  _status.stringValue = status;
}

@end
