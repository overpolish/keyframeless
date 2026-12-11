/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextScene.h"

// A pose as a transform of frame space about `centre`: offsets are in ems
// and run down the picture, rotation runs clockwise on it.
static CGAffineTransform TextPoseTransform(TextPose pose, CGPoint centre, CGFloat em) {
  CGAffineTransform transform =
      CGAffineTransformMakeTranslation(centre.x + pose.offsetX * em, centre.y - pose.offsetY * em);
  transform = CGAffineTransformRotate(transform, -pose.rotate * M_PI / 180);
  transform = CGAffineTransformScale(transform, pose.scale, pose.scale);
  return CGAffineTransformTranslate(transform, -centre.x, -centre.y);
}

static CGPoint TextCentre(CGRect rect) {
  return CGPointMake(CGRectGetMidX(rect), CGRectGetMidY(rect));
}

@implementation TextScene {
  CGAffineTransform _whole;
  CGFloat _alpha;
  NSMutableData *_transforms, *_alphas;
}

+ (instancetype)sceneWithState:(TextState *)state frame:(CGSize)frame {
  TextLayout *layout = [TextLayout layoutWithText:state.displayText
                                            style:state.style
                                            frame:frame
                                        placement:state.placement];
  return layout ? [[self alloc] initWithState:state layout:layout] : nil;
}

- (instancetype)initWithState:(TextState *)state layout:(TextLayout *)layout {
  if (!(self = [super init])) return nil;
  _state = state;
  _layout = layout;
  _em = state.style.size;
  TextTiming timing = state.timing;
  TextMotion *motion = state.look.motion;
  TextPose whole = [motion wholePoseAt:timing.elapsed duration:timing.duration play:timing.play];
  _whole = TextPoseTransform(whole, TextCentre(layout.box), _em);
  _alpha = whole.opacity;
  BOOL moving = !TextPoseIsRest(whole);
  NSArray<TextWord *> *words = layout.words;
  _transforms = [NSMutableData dataWithLength:MAX(words.count, (NSUInteger)1) * sizeof(CGAffineTransform)];
  _alphas = [NSMutableData dataWithLength:MAX(words.count, (NSUInteger)1) * sizeof(CGFloat)];
  CGAffineTransform *transforms = _transforms.mutableBytes;
  CGFloat *alphas = _alphas.mutableBytes;
  for (NSUInteger i = 0; i < words.count; ++i) {
    TextPose pose = [motion poseOfWord:i of:words.count at:timing.elapsed duration:timing.duration play:timing.play];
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

- (void)drawGlyphsInContext:(CGContextRef)context {
  [self.layout drawGlyphsInContext:context transforms:_transforms.bytes alphas:_alphas.bytes alpha:_alpha];
}

- (void)paintBackgroundInContext:(CGContextRef)context {
  TextBackgroundLook background = self.state.look.background;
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

- (void)paint:(TextPaint)paint inContext:(CGContextRef)context {
  TextLook *look = self.state.look;
  CGFloat outline = look.outline.on ? look.outline.width * self.em : 0;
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
    [self paintBackgroundInContext:context];
    break;
  case TextPaintFace:
    CGContextSetTextDrawingMode(context, kCGTextFill);
    [self drawGlyphsInContext:context];
    break;
  case TextPaintOutline:
    // The stroke straddles the glyph's edge, so twice the width shows the
    // width outside it.
    CGContextSetLineWidth(context, outline * 2);
    CGContextSetTextDrawingMode(context, kCGTextStroke);
    if (outline > 0) [self drawGlyphsInContext:context];
    break;
  case TextPaintSilhouette: {
    CGFloat grow = outline + MAX(paint.spread, 0);
    CGContextSetLineWidth(context, grow * 2);
    CGContextSetTextDrawingMode(context, grow > 0 ? kCGTextFillStroke : kCGTextFill);
    [self drawGlyphsInContext:context];
    break;
  }
  }
  CGContextRestoreGState(context);
}

@end
