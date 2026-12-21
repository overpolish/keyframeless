/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
// How long each bundled template takes to pose and render a 4K frame through
// the render Final Cut Pro calls, GPU work included, and how much memory the
// process gains over many frames once warm, which should be nothing. Built
// optimised and without sanitisers by `KF_TEST_SUITES=Benchmark run.sh`.
#import "SceneSupport.h"
#import "TextFonts.h"
#import "TextMotionBlur.h"
#import "TextTemplate.h"

#import <mach/mach.h>

static const CGSize Frame4K = {3840, 2160};
enum { Warm = 5, Timed = 60, Soak = 300 };

static double Now(void) {
  return CFAbsoluteTimeGetCurrent();
}

static double FootprintMB(void) {
  task_vm_info_data_t info;
  mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
  if (task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&info, &count) != KERN_SUCCESS) return -1;
  return (double)info.phys_footprint / (1 << 20);
}

// Title-sized type, and type as big as Size 350 in a 1920 by 1080 title
// template shows in a 4K project, where every glyph input and distance field
// covers the most pixels.
static const CGFloat TypeSizes[] = {160, 700};

static TextState *StateAt(TextTemplate *textTemplate, double elapsed, CGFloat size) {
  TextState *still = TextPreviewState(textTemplate, size > 300 ? @"Big *type*" : @"Benchmark *title* text", size);
  // Exposed as a 60 fps frame is, so frames that move are motion blurred as
  // Final Cut Pro renders them.
  return TextPreviewAtTiming(still, (TextTiming){elapsed, 3, {YES, YES}, 1.0 / 60});
}

int main(void) {
  @autoreleasepool {
    RSMetal *metal = TestMetal();
    TextRegisterFontsInDirectory([NSURL fileURLWithPath:@(getenv("KF_FONTS"))]);
    NSURL *directory = [NSURL fileURLWithPath:@(getenv("KF_TEMPLATES"))];
    // Two baselines first: no layers, which is the fixed cost of drawing the
    // glyphs, measuring their shapes and copying out, and the face alone.
    NSMutableArray<TextTemplate *> *templates = [NSMutableArray array];
    [templates addObject:[TextTemplate templateWithManifest:@{@"id" : @"no-layers", @"number" : @9001, @"name" : @"none",
                                                              @"style" : @{@"layers" : @[]}}]];
    [templates addObject:[TextTemplate templateWithManifest:@{@"id" : @"face-only", @"number" : @9002, @"name" : @"face",
                                                              @"style" : @{@"layers" : @[ @{@"shader" : @"face"} ]}}]];
    [templates addObjectsFromArray:[[TextTemplateLibrary alloc] initWithBundledDirectory:directory userDirectory:nil].templates];
    MTLTextureDescriptor *descriptor = [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatRGBA16Float
                                                                                         width:(NSUInteger)Frame4K.width
                                                                                        height:(NSUInteger)Frame4K.height
                                                                                     mipmapped:NO];
    descriptor.usage = MTLTextureUsageRenderTarget;
    descriptor.storageMode = MTLStorageModePrivate;
    id<MTLTexture> output = [metal.device newTextureWithDescriptor:descriptor];
    CGRect whole = {CGPointZero, Frame4K};
    printf("%-12s %5s %9s %9s %9s %9s %10s\n", "template", "size", "pose ms", "render ms", "max ms", "frames/s", "soak MB");
    // KF_BENCHMARK_ONLY="box,glow" limits the run to those templates, and
    // KF_BENCHMARK_MOVING_SIZE=1 changes the size a little every frame, as a
    // keyframed Size does, so no frame finds its layout already made.
    NSString *only = @(getenv("KF_BENCHMARK_ONLY") ?: "");
    BOOL movingSize = getenv("KF_BENCHMARK_MOVING_SIZE") != NULL;
    NSSet<NSString *> *chosen = only.length ? [NSSet setWithArray:[only componentsSeparatedByString:@","]] : nil;
    for (TextTemplate *textTemplate in templates) for (size_t sized = 0; sized < sizeof TypeSizes / sizeof *TypeSizes; ++sized) {
      if (chosen && ![chosen containsObject:textTemplate.identifier]) continue;
      CGFloat size = TypeSizes[sized];
      double poseTotal = 0, renderTotal = 0, longest = 0;
      for (int i = 0; i < Warm + Timed; ++i) {
        @autoreleasepool {
          double elapsed = 3.0 * i / (Warm + Timed), started = Now();
          TextState *state = StateAt(textTemplate, elapsed, movingSize ? size + 0.01 * i : size);
          double posed = Now();
          if (!TextRenderExposed(state, Frame4K, whole, whole, metal, output, nil, NULL)) return 1;
          double rendered = Now();
          if (i < Warm) continue;
          poseTotal += posed - started;
          renderTotal += rendered - posed;
          longest = MAX(longest, rendered - started);
        }
      }
      double before = FootprintMB();
      for (int i = 0; i < Soak; ++i) {
        @autoreleasepool {
          TextRenderExposed(StateAt(textTemplate, 3.0 * i / Soak, size), Frame4K, whole, whole, metal, output, nil, NULL);
        }
      }
      double pose = poseTotal / Timed * 1000, render = renderTotal / Timed * 1000;
      printf("%-12s %5.0f %9.2f %9.2f %9.2f %9.0f %+10.1f\n", textTemplate.identifier.UTF8String, size, pose, render, longest * 1000,
             1000 / (pose + render), FootprintMB() - before);
    }
    // Twenty titles at once, a different template each, rendered on threads
    // side by side as Final Cut Pro calls the render, over a second of 60 fps
    // frames: how many titles a second the render keeps up with.
    if (!chosen) {
      enum { Titles = 20, Frames = 60 };
      NSArray<TextTemplate *> *bundled = [templates subarrayWithRange:NSMakeRange(2, templates.count - 2)];
      NSMutableArray<id<MTLTexture>> *outputs = [NSMutableArray array];
      for (int i = 0; i < Titles; ++i) [outputs addObject:[metal.device newTextureWithDescriptor:descriptor]];
      double started = Now();
      for (int frame = 0; frame < Frames; ++frame) {
        dispatch_apply(Titles, DISPATCH_APPLY_AUTO, ^(size_t title) {
          @autoreleasepool {
            TextTemplate *textTemplate = bundled[title % bundled.count];
            TextRenderExposed(StateAt(textTemplate, 1.5 + frame / 60.0, TypeSizes[0]), Frame4K, whole, whole, metal, outputs[title], nil, NULL);
          }
        });
      }
      double took = Now() - started;
      printf("\n%d titles at once: %.0f titles/s, %.1f fps for all %d (60 needs %d titles/s)\n", Titles,
             Titles * Frames / took, Frames / took, Titles, Titles * 60);
    }
  }
  return 0;
}
