/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextScene_Private.h"

// A pose as a transform of frame space about `centre`: offsets are in ems
// and run down the picture, rotation runs clockwise on it. A flat transform
// has no perspective, so turning about an axis narrows the piece across it by
// the turn's cosine, edge on at 90 degrees, as a card seen from afar does.
static CGAffineTransform TextPoseTransform(TextPose pose, CGPoint centre, CGFloat em) {
  CGAffineTransform transform =
      CGAffineTransformMakeTranslation(centre.x + pose.offsetX * em, centre.y - pose.offsetY * em);
  transform = CGAffineTransformRotate(transform, -pose.rotate * M_PI / 180);
  transform = CGAffineTransformScale(transform, pose.scale * cos(pose.rotateY * M_PI / 180),
                                     pose.scale * cos(pose.rotateX * M_PI / 180));
  return CGAffineTransformTranslate(transform, -centre.x, -centre.y);
}

static CGPoint TextCentre(CGRect rect) {
  return CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
}

@implementation TextScene

+ (instancetype)sceneWithState:(TextState *)state frame:(CGSize)frame {
  TextLayout *layout = [state layoutForFrame:frame];
  return layout ? [[self alloc] initWithState:state layout:layout] : nil;
}

- (instancetype)initWithState:(TextState *)state layout:(TextLayout *)layout {
  if (!(self = [super init])) return nil;
  _state = state;
  _layout = layout;
  _em = state.style.size;
  TextTiming timing = state.timing;
  TextLook *look = state.look;
  TextMotion *motion = look.motion;
  TextPose whole = [motion wholePoseAt:timing.elapsed duration:timing.duration play:timing.play];
  _whole = TextPoseTransform(whole, TextCentre(layout.box), _em);
  _alpha = whole.opacity;
  BOOL moving = !TextPoseIsRest(whole);
  NSArray<TextWord *> *words = layout.words;
  NSUInteger count = words.count;
  _words = words;
  // The words are said over the clip up to where its out motion starts.
  double span = timing.duration - (timing.play.out ? [motion.out durationForWords:count] : 0);
  if (span <= 0) span = timing.duration;
  _said = look.followsSpeech ? TextSaidAt(timing.elapsed, count, span) : (TextSaid){NSNotFound, 0};
  TextWords *settings = look.words;
  BOOL reveal = settings.reveal && timing.play.in && timing.duration > 0;
  NSUInteger visible = timing.duration > 0 ? settings.visible : 0;
  _transforms = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(CGAffineTransform)];
  _alphas = [NSMutableData dataWithLength:MAX(count, (NSUInteger)1) * sizeof(CGFloat)];
  CGAffineTransform *transforms = _transforms.mutableBytes;
  CGFloat *alphas = _alphas.mutableBytes;
  for (NSUInteger i = 0; i < count; ++i) {
    TextPose pose;
    if (reveal) {
      pose = [motion wordInPoseAt:timing.elapsed - TextWordSaidAt(i, count, span)];
      TextMotionPlay outOnly = {NO, timing.play.out};
      pose = TextPoseCombined(pose, [motion poseOfWord:i of:count at:timing.elapsed duration:timing.duration play:outOnly]);
    } else {
      pose = [motion poseOfWord:i of:count at:timing.elapsed duration:timing.duration play:timing.play];
    }
    // Showing only the latest words, each goes off as the word `visible`
    // after it is said.
    if (visible && i + visible < count)
      pose = TextPoseCombined(pose, [motion wordOutPoseAt:timing.elapsed - TextWordSaidAt(i + visible, count, span)]);
    transforms[i] = TextPoseTransform(pose, TextCentre(words[i].bounds), _em);
    alphas[i] = pose.opacity * whole.opacity;
    moving = moving || !TextPoseIsRest(pose);
  }
  _moving = moving;
  return self;
}

- (CGRect)bounds {
  if (self.moving) return CGRectInfinite;
  CGFloat reach = self.state.look.reach * self.em;
  return CGRectInset(self.layout.drawBounds, -reach, -reach);
}

// Picking words by the said word scales their alphas, leaving the rest at 0,
// which the layout skips, and glyphs between words with them.
- (void)drawGlyphs:(TextGlyphs)which words:(TextWordPick)pick inContext:(CGContextRef)context {
  NSUInteger said = self.said.word;
  if (pick == TextWordPickAll || (pick == TextWordPickUnsaid && said == NSNotFound)) {
    [self.layout drawGlyphs:which inContext:context transforms:_transforms.bytes alphas:_alphas.bytes alpha:_alpha];
    return;
  }
  if (said == NSNotFound) return;
  NSMutableData *picked = [_alphas mutableCopy];
  CGFloat *alphas = picked.mutableBytes;
  NSUInteger count = _words.count;
  if (pick == TextWordPickUnsaid) {
    alphas[said] = 0;
  } else {
    CGFloat strength = pick == TextWordPickSaidFading ? TextSaidFadeAt(self.said.since) : 1;
    for (NSUInteger i = 0; i < count; ++i)
      alphas[i] *= i == said ? strength : pick == TextWordPickSaidFading && i + 1 == said ? 1 - strength : 0;
  }
  [self.layout drawGlyphs:which
                inContext:context
               transforms:_transforms.bytes
                   alphas:alphas
                    alpha:pick == TextWordPickUnsaid ? _alpha : 0];
}

- (void)paintBackground:(TextLayer *)background inContext:(CGContextRef)context {
  CGFloat padding = background.padding * self.em, radius = background.radius * self.em;
  NSMutableArray<NSValue *> *boxes = [NSMutableArray array];
  if (background.shape == TextBackgroundLines) {
    for (TextLine *line in self.layout.lines)
      if (line.bounds.size.width > 0) [boxes addObject:@(CGRectInset(line.bounds, -padding, -padding))];
  } else {
    [boxes addObject:@(CGRectInset(self.layout.box, -padding, -padding))];
  }
  CGContextSetAlpha(context, _alpha);
  for (NSValue *box in boxes) {
    CGRect rect = box.rectValue;
    CGFloat corner = MIN(radius, MIN(rect.size.width, rect.size.height) / 2);
    CGPathRef path = CGPathCreateWithRoundedRect(rect, corner, corner, NULL);
    CGContextAddPath(context, path);
    CGPathRelease(path);
  }
  CGContextFillPath(context);
}

- (void)paint:(TextPaint)paint layer:(TextLayer *)layer inContext:(CGContextRef)context {
  CGFloat outline = self.state.look.outlineWidth * self.em;
  CGContextSaveGState(context);
  CGContextSetGrayFillColor(context, 1, 1);
  CGContextSetGrayStrokeColor(context, 1, 1);
  CGContextSetLineJoin(context, kCGLineJoinRound);
  CGContextSetLineCap(context, kCGLineCapRound);
  // A shadow falls across the picture whichever way the text turns.
  CGContextTranslateCTM(context, paint.offset.x, paint.offset.y);
  CGContextConcatCTM(context, _whole);
  switch (paint.kind) {
  case TextPaintBackground:
    if (layer) [self paintBackground:layer inContext:context];
    break;
  case TextPaintFace:
    CGContextSetTextDrawingMode(context, kCGTextFill);
    [self drawGlyphs:paint.glyphs words:paint.words inContext:context];
    break;
  case TextPaintPill:
  case TextPaintUnderline:
    if (layer) [self paintSaidMark:paint.kind layer:layer inContext:context];
    break;
  case TextPaintOutline: {
    // The stroke straddles the glyph's edge, so twice the width shows the
    // width outside it.
    CGFloat width = layer.width * self.em;
    CGContextSetLineWidth(context, width * 2);
    CGContextSetTextDrawingMode(context, kCGTextStroke);
    if (width > 0) [self drawGlyphs:TextGlyphsAll words:paint.words inContext:context];
    break;
  }
  case TextPaintSilhouette: {
    CGFloat grow = outline + MAX(paint.spread, 0);
    CGContextSetLineWidth(context, grow * 2);
    CGContextSetTextDrawingMode(context, grow > 0 ? kCGTextFillStroke : kCGTextFill);
    [self drawGlyphs:TextGlyphsAll words:paint.words inContext:context];
    break;
  }
  }
  CGContextRestoreGState(context);
}

@end
