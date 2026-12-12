/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextGlyphSkeleton.h"

// The eight neighbours clockwise from above, rows running down.
static const long TextAcross[8] = {0, 1, 1, 1, 0, -1, -1, -1};
static const long TextDown[8] = {-1, -1, 0, 1, 1, 1, 0, -1};

static inline uint8_t TextOn(const uint8_t *mask, size_t width, size_t height, long x, long y) {
  return x >= 0 && y >= 0 && (size_t)x < width && (size_t)y < height ? mask[(size_t)y * width + (size_t)x] : 0;
}

static int TextNeighbours(const uint8_t *mask, size_t width, size_t height, long x, long y) {
  int count = 0;
  for (int i = 0; i < 8; ++i) count += TextOn(mask, width, height, x + TextAcross[i], y + TextDown[i]) ? 1 : 0;
  return count;
}

// How many separate runs of neighbours surround a pixel: 1 at a line's end,
// 2 along it and 3 or more where lines meet.
static int TextBranches(const uint8_t *mask, size_t width, size_t height, long x, long y) {
  int count = 0;
  for (int i = 0; i < 8; ++i)
    count += !TextOn(mask, width, height, x + TextAcross[i], y + TextDown[i]) &&
             TextOn(mask, width, height, x + TextAcross[(i + 1) % 8], y + TextDown[(i + 1) % 8]);
  return count;
}

// One line of the exact squared distance transform of Felzenszwalb and
// Huttenlocher: the lower envelope of the parabolas rooted at each sample.
static void TextDistanceLine(const float *f, size_t n, float *d, int *v, float *z) {
  int k = 0;
  v[0] = 0;
  z[0] = -INFINITY;
  z[1] = INFINITY;
  for (int q = 1; q < (int)n; ++q) {
    float s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0f * q - 2.0f * v[k]);
    while (s <= z[k]) {
      --k;
      s = ((f[q] + q * q) - (f[v[k]] + v[k] * v[k])) / (2.0f * q - 2.0f * v[k]);
    }
    ++k;
    v[k] = q;
    z[k] = s;
    z[k + 1] = INFINITY;
  }
  k = 0;
  for (int q = 0; q < (int)n; ++q) {
    while (z[k + 1] < q) ++k;
    d[q] = (float)((q - v[k]) * (q - v[k])) + f[v[k]];
  }
}

void TextDistanceInside(const uint8_t *mask, size_t width, size_t height, float *radius) {
  size_t longest = MAX(width, height);
  float *f = malloc(longest * sizeof(float)), *d = malloc(longest * sizeof(float)), *z = malloc((longest + 1) * sizeof(float));
  int *v = malloc(longest * sizeof(int));
  for (size_t i = 0; i < width * height; ++i) radius[i] = mask[i] ? 1e20f : 0;
  for (size_t x = 0; x < width; ++x) {
    for (size_t y = 0; y < height; ++y) f[y] = radius[y * width + x];
    TextDistanceLine(f, height, d, v, z);
    for (size_t y = 0; y < height; ++y) radius[y * width + x] = d[y];
  }
  for (size_t y = 0; y < height; ++y) {
    memcpy(f, radius + y * width, width * sizeof(float));
    TextDistanceLine(f, width, d, v, z);
    for (size_t x = 0; x < width; ++x) radius[y * width + x] = sqrtf(d[x]);
  }
  free(f);
  free(d);
  free(z);
  free(v);
}

// Zhang and Suen's thinning: each pass peels the pixels on one side of every
// shape that neither end a line nor join two parts.
void TextThin(uint8_t *mask, size_t width, size_t height) {
  NSMutableData *marks = [NSMutableData dataWithLength:width * height];
  uint8_t *peel = marks.mutableBytes;
  for (BOOL changed = YES; changed;) {
    changed = NO;
    for (int pass = 0; pass < 2; ++pass) {
      memset(peel, 0, width * height);
      for (size_t y = 0; y < height; ++y)
        for (size_t x = 0; x < width; ++x) {
          if (!mask[y * width + x]) continue;
          uint8_t p[8];
          for (int i = 0; i < 8; ++i) p[i] = TextOn(mask, width, height, (long)x + TextAcross[i], (long)y + TextDown[i]);
          int neighbours = TextNeighbours(mask, width, height, (long)x, (long)y);
          if (neighbours < 2 || neighbours > 6 || TextBranches(mask, width, height, (long)x, (long)y) != 1) continue;
          BOOL keep = pass == 0 ? (p[0] && p[2] && p[4]) || (p[2] && p[4] && p[6]) : (p[0] && p[2] && p[6]) || (p[0] && p[4] && p[6]);
          if (!keep) peel[y * width + x] = 1;
        }
      for (size_t i = 0; i < width * height; ++i)
        if (peel[i]) {
          mask[i] = 0;
          changed = YES;
        }
    }
  }
}

void TextPruneSpurs(uint8_t *mask, size_t width, size_t height, const float *radius) {
  for (int round = 0; round < 2; ++round)
    for (size_t y = 0; y < height; ++y)
      for (size_t x = 0; x < width; ++x) {
        if (!mask[y * width + x] || TextNeighbours(mask, width, height, (long)x, (long)y) != 1) continue;
        // Walk from the end towards where the branch meets a line.
        NSMutableData *path = [NSMutableData data];
        long cx = (long)x, cy = (long)y, px = -1, py = -1;
        BOOL meets = NO;
        for (int step = 0; step < 64; ++step) {
          if (step > 0 && TextBranches(mask, width, height, cx, cy) >= 3) {
            meets = YES;
            break;
          }
          long point[2] = {cx, cy};
          [path appendBytes:point length:sizeof point];
          long nx = -1, ny = -1;
          int found = 0;
          for (int i = 0; i < 8; ++i) {
            long ax = cx + TextAcross[i], ay = cy + TextDown[i];
            if (!TextOn(mask, width, height, ax, ay) || (ax == px && ay == py)) continue;
            BOOL walked = NO;
            const long *walkedPoints = path.bytes;
            for (NSUInteger j = 0; j < path.length / sizeof point; ++j)
              walked |= walkedPoints[2 * j] == ax && walkedPoints[2 * j + 1] == ay;
            if (walked) continue;
            if (!found++) {
              nx = ax;
              ny = ay;
            }
          }
          if (!found) break;
          px = cx;
          py = cy;
          cx = nx;
          cy = ny;
        }
        NSUInteger length = path.length / (2 * sizeof(long));
        if (!meets || length >= 1.5 * radius[(size_t)cy * width + (size_t)cx] + 2) continue;
        const long *points = path.bytes;
        for (NSUInteger j = 0; j < length; ++j) mask[(size_t)points[2 * j + 1] * width + (size_t)points[2 * j]] = 0;
      }
}

// Follows a line from (x, y), at each step taking the unwalked neighbour that
// carries on most nearly in the direction the line has been running.
static NSData *TextWalk(const uint8_t *mask, uint8_t *walked, size_t width, size_t height, long x, long y) {
  NSMutableData *line = [NSMutableData data];
  CGPoint start = CGPointMake(x, y);
  [line appendBytes:&start length:sizeof start];
  walked[(size_t)y * width + (size_t)x] = 1;
  for (;;) {
    NSUInteger count = line.length / sizeof(CGPoint);
    const CGPoint *points = line.bytes;
    CGPoint back = points[count > 5 ? count - 6 : 0];
    CGFloat dx = x - back.x, dy = y - back.y, norm = hypot(dx, dy);
    int best = -1;
    CGFloat bestScore = -INFINITY;
    for (int i = 0; i < 8; ++i) {
      long ax = x + TextAcross[i], ay = y + TextDown[i];
      if (!TextOn(mask, width, height, ax, ay) || walked[(size_t)ay * width + (size_t)ax]) continue;
      CGFloat step = hypot(TextAcross[i], TextDown[i]);
      CGFloat score = norm > 0 ? (TextAcross[i] * dx + TextDown[i] * dy) / (step * norm) : (step > 1.2 ? 0 : 1);
      if (score > bestScore) {
        bestScore = score;
        best = i;
      }
    }
    if (best < 0) break;
    long nx = x + TextAcross[best], ny = y + TextDown[best];
    // The other unwalked pixels touching both this one and the next are the
    // line's own stair steps, not branches.
    for (int i = 0; i < 8; ++i) {
      long ax = x + TextAcross[i], ay = y + TextDown[i];
      if (TextOn(mask, width, height, ax, ay) && labs(ax - nx) <= 1 && labs(ay - ny) <= 1 &&
          TextBranches(mask, width, height, ax, ay) < 3)
        walked[(size_t)ay * width + (size_t)ax] = 1;
    }
    x = nx;
    y = ny;
    walked[(size_t)y * width + (size_t)x] = 1;
    CGPoint next = CGPointMake(x, y);
    [line appendBytes:&next length:sizeof next];
  }
  // A loop walked round to where it began closes on it.
  NSUInteger count = line.length / sizeof(CGPoint);
  if (count > 4 && labs(x - (long)start.x) <= 1 && labs(y - (long)start.y) <= 1) [line appendBytes:&start length:sizeof start];
  return line;
}

NSArray<NSData *> *TextTraceLines(const uint8_t *mask, size_t width, size_t height) {
  NSMutableData *walkedData = [NSMutableData dataWithLength:width * height];
  uint8_t *walked = walkedData.mutableBytes;
  NSMutableArray<NSData *> *lines = [NSMutableArray array];
  // Lines with ends first, from their ends; what is left are closed loops.
  for (int loops = 0; loops < 2; ++loops)
    for (size_t y = 0; y < height; ++y)
      for (size_t x = 0; x < width; ++x) {
        if (!mask[y * width + x] || walked[y * width + x]) continue;
        if (!loops && TextNeighbours(mask, width, height, (long)x, (long)y) > 1) continue;
        [lines addObject:TextWalk(mask, walked, width, height, (long)x, (long)y)];
      }
  NSMutableArray<NSData *> *kept = [NSMutableArray array];
  for (NSData *line in lines) {
    if (line.length >= 3 * sizeof(CGPoint)) {
      [kept addObject:line];
      continue;
    }
    // A short line on its own is a dot; one touching a longer line is left
    // over from it.
    const CGPoint *points = line.bytes;
    BOOL touches = NO;
    for (NSData *other in lines) {
      if (other == line || other.length < 3 * sizeof(CGPoint)) continue;
      const CGPoint *near = other.bytes;
      for (NSUInteger i = 0; i < other.length / sizeof(CGPoint) && !touches; ++i)
        for (NSUInteger j = 0; j < line.length / sizeof(CGPoint); ++j)
          touches |= fabs(near[i].x - points[j].x) <= 2 && fabs(near[i].y - points[j].y) <= 2;
    }
    if (!touches) [kept addObject:line];
  }
  return kept;
}
