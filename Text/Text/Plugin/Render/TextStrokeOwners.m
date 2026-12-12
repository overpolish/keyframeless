/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextStrokeOwners.h"

#import <Foundation/Foundation.h>

// Stamps where a run of the strokes, from `from` to `to` in the region's
// pixels, covers with its thickness, `radius` at either end in those pixels:
// each pixel it covers that no earlier run has takes where along the strokes
// its nearest point lies and how much that changes a frame pixel on.
static void TextStampOwner(CGPoint from, CGPoint to, CGPoint radius, CGPoint along, CGFloat rate, size_t width, size_t height,
                           simd_float2 *owner) {
  CGFloat reach = MAX(radius.x, radius.y);
  long left = MAX((long)floor(MIN(from.x, to.x) - reach), 0L), right = MIN((long)ceil(MAX(from.x, to.x) + reach), (long)width - 1);
  long bottom = MAX((long)floor(MIN(from.y, to.y) - reach), 0L), top = MIN((long)ceil(MAX(from.y, to.y) + reach), (long)height - 1);
  CGFloat dx = to.x - from.x, dy = to.y - from.y, lengthSquared = dx * dx + dy * dy;
  for (long y = bottom; y <= top; ++y)
    for (long x = left; x <= right; ++x) {
      size_t at = (height - 1 - (size_t)y) * width + (size_t)x;
      if (owner[at].x >= 0) continue;
      CGFloat px = x + 0.5 - from.x, py = y + 0.5 - from.y;
      CGFloat t = lengthSquared > 0 ? MIN(MAX((px * dx + py * dy) / lengthSquared, 0.0), 1.0) : 0;
      if (hypot(px - dx * t, py - dy * t) <= radius.x + (radius.y - radius.x) * t)
        owner[at] = (simd_float2){(float)(along.x + along.y * t), (float)rate};
    }
}

// Gives every uncovered pixel of the glyphs the owner of the nearest covered
// one, spreading out from those.
static void TextFillOwners(simd_float2 *owner, const uint8_t *shape, size_t width, size_t height) {
  NSMutableData *queueData = [NSMutableData dataWithLength:width * height * sizeof(uint32_t)];
  uint32_t *queue = queueData.mutableBytes;
  size_t head = 0, tail = 0;
  for (size_t i = 0; i < width * height; ++i)
    if (owner[i].x >= 0) queue[tail++] = (uint32_t)i;
  while (head < tail) {
    size_t at = queue[head++], x = at % width, y = at / width;
    for (long dy = -1; dy <= 1; ++dy)
      for (long dx = -1; dx <= 1; ++dx) {
        long nx = (long)x + dx, ny = (long)y + dy;
        if ((!dx && !dy) || nx < 0 || ny < 0 || (size_t)nx >= width || (size_t)ny >= height) continue;
        size_t next = (size_t)ny * width + (size_t)nx;
        if (owner[next].x >= 0 || !shape[4 * next]) continue;
        owner[next] = owner[at];
        queue[tail++] = (uint32_t)next;
      }
  }
}

// A box blur of `data` over `reach` pixels either way, along rows then
// columns.
static void TextBoxBlur(float *data, float *line, size_t width, size_t height, long reach) {
  for (int pass = 0; pass < 2; ++pass) {
    size_t lines = pass ? width : height, length = pass ? height : width, step = pass ? width : 1, next = pass ? 1 : width;
    for (size_t l = 0; l < lines; ++l) {
      float *start = data + l * next;
      for (size_t i = 0; i < length; ++i) line[i] = start[i * step];
      double sum = 0;
      for (long i = -reach; i <= reach; ++i) sum += line[MIN(MAX(i, 0L), (long)length - 1)];
      for (size_t i = 0; i < length; ++i) {
        start[i * step] = (float)(sum / (2 * reach + 1));
        sum += line[MIN((long)i + reach + 1, (long)length - 1)] - line[MAX((long)i - reach, 0L)];
      }
    }
  }
}

// Blurs the traced owners through the glyphs, each pixel weighing only the
// traced pixels of the glyphs around it.
static void TextSmoothTracedOwners(simd_float2 *owner, const uint8_t *shape, size_t width, size_t height, CGFloat thickness) {
  size_t pixels = width * height;
  NSMutableData *weightData = [NSMutableData dataWithLength:pixels * sizeof(float)];
  NSMutableData *alongData = [NSMutableData dataWithLength:pixels * sizeof(float)];
  NSMutableData *rateData = [NSMutableData dataWithLength:pixels * sizeof(float)];
  NSMutableData *lineData = [NSMutableData dataWithLength:MAX(width, height) * sizeof(float)];
  float *weight = weightData.mutableBytes, *along = alongData.mutableBytes, *rate = rateData.mutableBytes, *line = lineData.mutableBytes;
  BOOL any = NO;
  for (size_t i = 0; i < pixels; ++i) {
    BOOL tracedGlyph = shape[4 * i] && owner[i].x >= 0 && owner[i].y < 0;
    weight[i] = tracedGlyph;
    along[i] = tracedGlyph ? owner[i].x : 0;
    rate[i] = tracedGlyph ? -owner[i].y : 0;
    any |= tracedGlyph;
  }
  if (!any) return;
  // Three box blurs come close to a Gaussian about a stroke's thickness wide.
  long reach = MAX(1L, lround(thickness / 2));
  for (int round = 0; round < 3; ++round) {
    TextBoxBlur(weight, line, width, height, reach);
    TextBoxBlur(along, line, width, height, reach);
    TextBoxBlur(rate, line, width, height, reach);
  }
  for (size_t i = 0; i < pixels; ++i)
    if (shape[4 * i] && owner[i].y < 0 && weight[i] > 1e-4f) owner[i] = (simd_float2){along[i] / weight[i], -rate[i] / weight[i]};
}

// A binary min-heap of pixels by the moment they are written.
typedef struct {
  float *moment;
  uint32_t *pixel;
  size_t count;
} TextPixelHeap;

static void TextHeapPush(TextPixelHeap *heap, float moment, uint32_t pixel) {
  size_t at = heap->count++;
  while (at > 0 && heap->moment[(at - 1) / 2] > moment) {
    heap->moment[at] = heap->moment[(at - 1) / 2];
    heap->pixel[at] = heap->pixel[(at - 1) / 2];
    at = (at - 1) / 2;
  }
  heap->moment[at] = moment;
  heap->pixel[at] = pixel;
}

static uint32_t TextHeapPop(TextPixelHeap *heap) {
  uint32_t top = heap->pixel[0];
  float moment = heap->moment[--heap->count];
  uint32_t pixel = heap->pixel[heap->count];
  size_t at = 0;
  for (;;) {
    size_t child = 2 * at + 1;
    if (child >= heap->count) break;
    if (child + 1 < heap->count && heap->moment[child + 1] < heap->moment[child]) ++child;
    if (heap->moment[child] >= moment) break;
    heap->moment[at] = heap->moment[child];
    heap->pixel[at] = heap->pixel[child];
    at = child;
  }
  heap->moment[at] = moment;
  heap->pixel[at] = pixel;
  return top;
}

// Smoothing leaves pockets written before everything around them, which
// would appear on their own, apart from the ink. As sinks are filled in a
// height map, each pocket is raised to the moment it first touches what is
// written: flooding out from the first pixel written of each joined piece of
// traced glyph, a pixel is never written before the neighbour it is reached
// from, so the ink only grows from ink.
static void TextFillPockets(simd_float2 *owner, const uint8_t *shape, size_t width, size_t height) {
  size_t pixels = width * height;
  NSMutableData *seenData = [NSMutableData dataWithLength:pixels], *queueData = [NSMutableData dataWithLength:pixels * sizeof(uint32_t)];
  // Every pixel goes on the heap at most once.
  NSMutableData *momentData = [NSMutableData dataWithLength:pixels * sizeof(float)];
  NSMutableData *pixelData = [NSMutableData dataWithLength:pixels * sizeof(uint32_t)];
  uint8_t *seen = seenData.mutableBytes;
  uint32_t *queue = queueData.mutableBytes;
  TextPixelHeap heap = {momentData.mutableBytes, pixelData.mutableBytes, 0};
  BOOL (^traced)(size_t) = ^BOOL(size_t i) { return shape[4 * i] && owner[i].x >= 0 && owner[i].y < 0; };
  // The first pixel written of each joined piece starts the flood.
  for (size_t i = 0; i < pixels; ++i) {
    if (seen[i] || !traced(i)) continue;
    size_t head = 0, tail = 0, first = i;
    queue[tail++] = (uint32_t)i;
    seen[i] = 1;
    while (head < tail) {
      size_t at = queue[head++], x = at % width, y = at / width;
      if (owner[at].x < owner[first].x) first = at;
      for (long dy = -1; dy <= 1; ++dy)
        for (long dx = -1; dx <= 1; ++dx) {
          long nx = (long)x + dx, ny = (long)y + dy;
          if (nx < 0 || ny < 0 || (size_t)nx >= width || (size_t)ny >= height) continue;
          size_t next = (size_t)ny * width + (size_t)nx;
          if (seen[next] || !traced(next)) continue;
          seen[next] = 1;
          queue[tail++] = (uint32_t)next;
        }
    }
    TextHeapPush(&heap, owner[first].x, (uint32_t)first);
    seen[first] = 2;
  }
  while (heap.count) {
    size_t at = TextHeapPop(&heap), x = at % width, y = at / width;
    for (long dy = -1; dy <= 1; ++dy)
      for (long dx = -1; dx <= 1; ++dx) {
        long nx = (long)x + dx, ny = (long)y + dy;
        if (nx < 0 || ny < 0 || (size_t)nx >= width || (size_t)ny >= height) continue;
        size_t next = (size_t)ny * width + (size_t)nx;
        if (seen[next] != 1) continue;
        seen[next] = 2;
        owner[next].x = MAX(owner[next].x, owner[at].x);
        TextHeapPush(&heap, owner[next].x, (uint32_t)next);
      }
  }
}

void TextStampOwners(const TextStrokeSegment *segment, const uint8_t *traced, NSUInteger count, CGAffineTransform toRegion,
                     size_t width, size_t height, simd_float2 *owner, const uint8_t *shape) {
  CGFloat scale = sqrt(fabs(toRegion.a * toRegion.d - toRegion.b * toRegion.c)), tracedThickness = 0;
  NSUInteger tracedCount = 0;
  // Runs of segments about half a stroke's thickness long, so each pixel is
  // stamped a few times rather than once for every short segment nearby.
  for (NSUInteger first = 0; first < count;) {
    NSUInteger last = first;
    CGFloat length = hypot(segment[first].to.x - segment[first].from.x, segment[first].to.y - segment[first].from.y);
    CGFloat piece = MAX(2 / scale, 0.5 * MIN(segment[first].radius.x, segment[first].radius.y));
    while (last + 1 < count && length < piece && traced[last + 1] == traced[first] && simd_equal(segment[last + 1].from, segment[last].to)) {
      ++last;
      length += hypot(segment[last].to.x - segment[last].from.x, segment[last].to.y - segment[last].from.y);
    }
    CGPoint from = CGPointApplyAffineTransform(CGPointMake(segment[first].from.x, segment[first].from.y), toRegion);
    CGPoint to = CGPointApplyAffineTransform(CGPointMake(segment[last].to.x, segment[last].to.y), toRegion);
    CGFloat progress = segment[last].start + segment[last].length - segment[first].start;
    CGFloat straight = hypot(segment[last].to.x - segment[first].from.x, segment[last].to.y - segment[first].from.y);
    CGFloat rate = straight > 0 ? progress / straight : 0;
    TextStampOwner(from, to, CGPointMake(segment[first].radius.x * scale, segment[last].radius.y * scale),
                   CGPointMake(segment[first].start, progress), traced[first] ? -MAX(rate, 1e-9) : rate, width, height, owner);
    if (traced[first]) {
      tracedThickness += (segment[first].radius.x + segment[last].radius.y) * scale;
      ++tracedCount;
    }
    first = last + 1;
  }
  if (!shape) return;
  TextFillOwners(owner, shape, width, height);
  if (!tracedCount) return;
  TextSmoothTracedOwners(owner, shape, width, height, tracedThickness / tracedCount);
  TextFillPockets(owner, shape, width, height);
}
