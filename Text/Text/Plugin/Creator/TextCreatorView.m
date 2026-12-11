/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextCreatorView.h"

#import "TextCreatorControls.h"
#import "TextCreatorPanel.h"
#import "TextPreview.h"

// The preview stands for a 1080p frame, zoomed in until the text fills this
// share of its width, since a caption-sized line is small in a whole frame.
// A clip plays its motion over a stretch this long between coming on and
// going off.
static const CGSize TextPreviewFrame = {1920, 1080};
static const CGFloat TextPreviewFill = 0.7;
static const double TextPreviewHold = 1.2;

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
  NSButton *_play;
  NSTextField *_status;
  NSTimer *_timer;
  CFTimeInterval _playStart;
}

- (instancetype)initWithModel:(TextCreatorModel *)model sampleText:(NSString *)text typeSize:(CGFloat)size {
  NSRect frame = {NSZeroPoint, TextCreatorWindowSize};
  if (!(self = [super initWithFrame:frame])) return nil;
  _model = model;
  _text = text.length ? [text copy] : @"Text";
  _size = size > 0 ? size : 100;
  CGFloat side = TextCreatorRowWidth + 20, previewWidth = NSWidth(frame) - side - 32;
  _preview = [[TextCreatorPreview alloc]
      initWithFrame:NSMakeRect(16, NSHeight(frame) - 16 - previewWidth * 9 / 16, previewWidth, previewWidth * 9 / 16)];
  _preview.wantsLayer = YES;
  _preview.layer.cornerRadius = 6;
  _preview.layer.masksToBounds = YES;
  [self addSubview:_preview];

  _play = [NSButton buttonWithTitle:@"Play" target:self action:@selector(togglePlay:)];
  _play.frame = NSMakeRect(16, NSMinY(_preview.frame) - 40, 90, 28);
  [self addSubview:_play];
  NSButton *apply = [NSButton buttonWithTitle:@"Apply to Clip" target:self action:@selector(apply:)];
  apply.frame = NSMakeRect(NSMaxX(_preview.frame) - 290, 16, 130, 28);
  [self addSubview:apply];
  NSButton *save = [NSButton buttonWithTitle:@"Save as Template" target:self action:@selector(save:)];
  save.keyEquivalent = @"\r";
  save.frame = NSMakeRect(NSMaxX(_preview.frame) - 150, 16, 150, 28);
  [self addSubview:save];
  _status = [NSTextField labelWithString:@""];
  _status.textColor = NSColor.secondaryLabelColor;
  _status.frame = NSMakeRect(16, 20, NSMinX(apply.frame) - 24, 18);
  [self addSubview:_status];

  TextCreatorPanel *panel = [[TextCreatorPanel alloc] initWithModel:model];
  __weak TextCreatorView *weakSelf = self;
  panel.onChange = ^{
    [weakSelf refreshPreview];
  };
  NSScrollView *scroll = [[NSScrollView alloc] initWithFrame:NSMakeRect(NSWidth(frame) - side, 0, side, NSHeight(frame))];
  scroll.hasVerticalScroller = YES;
  scroll.drawsBackground = NO;
  scroll.documentView = panel;
  [self addSubview:scroll];
  [panel scrollPoint:NSZeroPoint];
  [self refreshPreview];
  return self;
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
  double duration = [style.look.motion.in durationForWords:words] + TextPreviewHold +
                    [style.look.motion.out durationForWords:words];
  double elapsed = fmod(NSProcessInfo.processInfo.systemUptime - _playStart, duration + 0.4);
  return (TextTiming){elapsed, duration, {YES, YES}};
}

- (void)refreshPreview {
  TextTemplate *style = [self currentStyle];
  TextState *still = TextPreviewState(style, _text, _size);
  // Zoomed on the still layout, so playing the motion never changes the zoom.
  TextLayout *layout = [TextLayout layoutWithText:still.displayText
                                            style:still.style
                                            frame:TextPreviewFrame
                                        placement:still.placement];
  CGFloat reach = 2 * still.look.reach * still.style.size;
  CGFloat zoom = layout ? MAX((CGRectGetWidth(layout.box) + reach) / (TextPreviewFrame.width * TextPreviewFill),
                              (CGRectGetHeight(layout.box) + reach) / (TextPreviewFrame.height * TextPreviewFill))
                        : 1;
  zoom = MIN(MAX(zoom, 0.25), 1);
  _preview.pictureFrame = CGSizeMake(TextPreviewFrame.width * zoom, TextPreviewFrame.height * zoom);
  _preview.state = [[TextState alloc] initWithText:still.text
                                              style:still.style
                                          placement:still.placement
                                               look:still.look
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
