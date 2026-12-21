/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextPlugin.h"

@import InspectorControls;
@import PluginHost;

#import "TextCreatorWindow.h"
#import "TextFontRow.h"
#import "TextFonts.h"
#import "TextParameters.h"
#import "TextRenderer.h"
#import "TextLookJSON.h"
#import "TextRenderStats.h"
#import "TextState.h"
#import "TextTemplate.h"
#import "TextTemplateRow.h"
#import "TextAnimateRow.h"
#import "TextSaidWordRow.h"
#import "TextSaidWordValue.h"
#import "TextSlotRow.h"
#import "TextStyleSlots.h"
#import "TextStyleRow.h"
#import "TextTextRow.h"

static NSError *TextPluginError(NSString *description) {
  return [NSError errorWithDomain:FxPlugErrorDomain
                             code:kFxError_APIUnavailable
                         userInfo:@{NSLocalizedDescriptionKey : description}];
}

@implementation TextPlugin {
  __weak id<PROAPIAccessing> _apiManager;
  // Created with the first custom view; one per instance, so every view of
  // this title refreshes from one host action per tick.
  KFInspectorClock *_inspectorClock;
}

+ (void)initialize {
  if (self == TextPlugin.class) TextRegisterBundledFonts();
}

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super init])) _apiManager = apiManager;
  TextStyleSlotsRegister();
  return self;
}

- (BOOL)properties:(NSDictionary *_Nonnull *)properties error:(NSError *_Nullable *)error {
  *properties = @{
    kFxPropertyKey_MayRemapTime : @NO,
    kFxPropertyKey_PixelTransformSupport : @(kFxPixelTransform_ScaleTranslate),
    kFxPropertyKey_VariesWhenParamsAreStatic : @NO,
  };
  return YES;
}

// A new title takes Box's style, the first bundled template, so it looks like
// a template from the start; without it, the base style. It is found by
// number, as the gallery's order is by name and takes in saved templates.
static TextTemplate *TextDefaultTemplate(void) {
  TextTemplate *box = [[TextTemplateLibrary shared] templateWithNumber:1];
  return box ?: [TextTemplate templateWithManifest:@{@"id" : @"base", @"number" : @1, @"name" : @"Base"}];
}

// The Style slots, hidden until a control keyframed in the Style panel claims
// one, and the list of those claimed (Core/TextStyleSlots.h). The template
// publishes the slots although they are hidden, as FCP shows only what it
// published when the title was applied.
static BOOL TextAddStyleSlots(id<FxParameterCreationAPI_v5> creation) {
  if (!KFAddHiddenString(creation, @"Style Slots", TextParameterStyleSlots, @"")) return NO;
  for (UInt32 slot = TextParameterStyleSlotFirst; slot < TextParameterStyleSlotFirst + TextStyleSlotCount; ++slot)
    if (![creation addCustomParameterWithName:@""
                                  parameterID:slot
                                 defaultValue:[KFPose emptyPose]
                               parameterFlags:kFxParameterFlag_CUSTOM_UI | kFxParameterFlag_USE_FULL_VIEW_WIDTH | kFxParameterFlag_HIDDEN])
      return NO;
  return YES;
}

// Everything but the Template row, Text, the Font row, the Style row, the
// Animate row and Said Word is hidden: a template, the Creator or one of
// those rows sets it (TextParameters.h).
- (BOOL)addParametersWithError:(NSError **)error {
  id<FxParameterCreationAPI_v5> creation = [_apiManager apiForProtocol:@protocol(FxParameterCreationAPI_v5)];
  if (!creation) {
    if (error) *error = TextPluginError(@"The host offers no parameter creation API.");
    return NO;
  }
  TextTemplate *initial = TextDefaultTemplate();
  TextColour colour = initial.textColour;
  FxParameterFlags hidden = kFxParameterFlag_HIDDEN;
  // The Keyframeless mark heads the inspector.
  return KFAddCustomView(creation, TextParameterHeader) && KFAddCustomView(creation, TextParameterTemplateRow) &&
         KFAddCustomView(creation, TextParameterTextRow) && KFAddCustomView(creation, TextParameterFontRow) &&
         KFAddCustomView(creation, TextParameterStyleRow) &&
         TextAddStyleSlots(creation) &&
         KFAddCustomView(creation, TextParameterAnimateRow) &&
         [creation addToggleButtonWithName:@"Animate In"
                               parameterID:TextParameterAnimateIn
                              defaultValue:YES
                            parameterFlags:hidden] &&
         [creation addToggleButtonWithName:@"Animate Out"
                               parameterID:TextParameterAnimateOut
                              defaultValue:YES
                            parameterFlags:hidden] &&
         [creation addToggleButtonWithName:@"Word by Word"
                               parameterID:TextParameterWordByWord
                              defaultValue:initial.look.words.reveal
                            parameterFlags:hidden] &&
         // A whole number in a custom parameter, so the host keyframes it
         // natively on the Said Word row's line and FCPXML can set it
         // (docs/host/parameters.md); at 0 with no keyframes the words are
         // paced evenly.
         KFAddCustomUIParameter(creation, TextParameterSaidWord, [TextSaidWordValue valueWithWord:0]) &&
         KFAddHiddenString(creation, @"Text", TextParameterString, @"Text") &&
         KFAddHiddenString(creation, @"Font Name", TextParameterFontName, initial.fontName) &&
         KFAddHiddenString(creation, @"Look", TextParameterLook, initial.look.JSONString) &&
         KFAddHiddenInt(creation, @"Template", TextParameterTemplate, (int)initial.number, 0, INT_MAX) &&
         [creation addFloatSliderWithName:@"Size"
                              parameterID:TextParameterSize
                             defaultValue:100
                             parameterMin:TextSizeMinimum
                             parameterMax:TextSizeMaximum
                                sliderMin:8
                                sliderMax:400
                                    delta:1
                           parameterFlags:hidden] &&
         KFAddHiddenInt(creation, @"Alignment", TextParameterAlignment, (int)initial.alignment, TextAlignmentLeft,
                        TextAlignmentRight) &&
         KFAddHiddenInt(creation, @"Anchor", TextParameterAnchor, (int)initial.anchor, TextAnchorTop,
                        TextAnchorBottom) &&
         [creation addFloatSliderWithName:@"Line Spacing"
                              parameterID:TextParameterLineSpacing
                             defaultValue:initial.lineSpacing * 100
                             parameterMin:TextLineSpacingMinimum
                             parameterMax:TextLineSpacingMaximum
                                sliderMin:-100
                                sliderMax:300
                                    delta:1
                           parameterFlags:hidden] &&
         [creation addFloatSliderWithName:@"Tracking"
                              parameterID:TextParameterTracking
                             defaultValue:initial.tracking
                             parameterMin:-100
                             parameterMax:500
                                sliderMin:-20
                                sliderMax:100
                                    delta:0.5
                           parameterFlags:hidden] &&
         [creation addFloatSliderWithName:@"Width"
                              parameterID:TextParameterWidth
                             defaultValue:0
                             parameterMin:0
                             parameterMax:TextWidthMaximum
                                sliderMin:0
                                sliderMax:3840
                                    delta:1
                           parameterFlags:hidden] &&
         [creation addColorParameterWithName:@"Color"
                                 parameterID:TextParameterColour
                                  defaultRed:colour.red
                                defaultGreen:colour.green
                                 defaultBlue:colour.blue
                                defaultAlpha:colour.alpha
                              // Text keeps every colour as sRGB, as templates and the
                              // Creator write them, and decodes it to linear light when
                              // it renders (Render/TextChain.h).
                              parameterFlags:hidden | kFxParameterFlag_DONT_REMAP_COLORS] &&
         [creation addPointParameterWithName:@"Position"
                                 parameterID:TextParameterPosition
                                    defaultX:0.5
                                    defaultY:0.5
                              parameterFlags:hidden];
}

- (NSView *)createViewForParameterID:(UInt32)parameterID {
  if (parameterID == TextParameterHeader) {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:@"inspector-logo" ofType:@"png"];
    return [[ICInspectorHeader alloc] initWithLogo:path ? [[NSImage alloc] initWithContentsOfFile:path] : nil];
  }
  if (parameterID != TextParameterFontRow && parameterID != TextParameterTemplateRow &&
      parameterID != TextParameterTextRow && parameterID != TextParameterStyleRow &&
      parameterID != TextParameterAnimateRow && parameterID != TextParameterSaidWord &&
      (parameterID < TextParameterStyleSlotFirst || parameterID >= TextParameterStyleSlotFirst + TextStyleSlotCount))
    return nil;
  if (parameterID >= TextParameterStyleSlotFirst) return [[TextSlotRow alloc] initWithFrame:NSZeroRect];
  if (!_inspectorClock) _inspectorClock = [[KFInspectorClock alloc] initWithManager:_apiManager];
  if (parameterID == TextParameterTemplateRow) {
    TextTemplateRow *row = [[TextTemplateRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
    __weak id<PROAPIAccessing> manager = _apiManager;
    __weak TextTemplateRow *weakRow = row;
    row.onOpenCreator = ^{
      id<PROAPIAccessing> strongManager = manager;
      if (strongManager && weakRow) TextOpenCreator(strongManager, weakRow);
    };
    return row;
  }
  if (parameterID == TextParameterTextRow)
    return [[TextTextRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
  if (parameterID == TextParameterStyleRow)
    return [[TextStyleRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
  if (parameterID == TextParameterAnimateRow)
    return [[TextAnimateRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
  if (parameterID == TextParameterSaidWord)
    return [[TextSaidWordRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
  return [[TextFontRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
}

- (NSSet<Class> *)classesForCustomParameterID:(UInt32)parameterID {
  return TextCustomParameterClasses(parameterID);
}

- (BOOL)pluginState:(NSData *_Nonnull *_Nullable)pluginState
             atTime:(CMTime)renderTime
            quality:(FxQuality)qualityLevel
              error:(NSError **)error {
  uint64_t started = TextRenderStatsStart();
  TextState *state = [TextState stateFromAPIManager:_apiManager atTime:renderTime];
  NSData *data = state.data;
  if (!data) {
    if (error) *error = TextPluginError(@"The text parameters could not be read.");
    return NO;
  }
  *pluginState = data;
  TextRenderStatsRecord(TextStatState, started);
  return YES;
}

- (BOOL)destinationImageRect:(FxRect *)destinationImageRect
                sourceImages:(NSArray<FxImageTile *> *)sourceImages
            destinationImage:(FxImageTile *)destinationImage
                 pluginState:(NSData *)pluginState
                      atTime:(CMTime)renderTime
                       error:(NSError **)outError {
  *destinationImageRect = destinationImage.imagePixelBounds;
  return YES;
}

// The picture under the title, which the host hands the filter on the title's
// Title Background, is needed just where the tile lands: each pixel of text is
// laid over the one under it.
- (BOOL)sourceTileRect:(FxRect *)sourceTileRect
      sourceImageIndex:(NSUInteger)sourceImageIndex
          sourceImages:(NSArray<FxImageTile *> *)sourceImages
   destinationTileRect:(FxRect)destinationTileRect
      destinationImage:(FxImageTile *)destinationImage
           pluginState:(NSData *)pluginState
                atTime:(CMTime)renderTime
                 error:(NSError **)outError {
  *sourceTileRect = destinationTileRect;
  return YES;
}

- (BOOL)renderDestinationImage:(FxImageTile *)destinationImage
                  sourceImages:(NSArray<FxImageTile *> *)sourceImages
                   pluginState:(NSData *)pluginState
                        atTime:(CMTime)renderTime
                         error:(NSError **)outError {
  uint64_t started = TextRenderStatsStart();
  TextState *state = [TextState stateWithData:pluginState];
  if (!state) {
    if (outError) *outError = TextPluginError(@"The render received no readable text state.");
    return NO;
  }
  BOOL rendered = TextRenderTile(state, destinationImage, sourceImages.firstObject, outError);
  TextRenderStatsRecord(TextStatRender, started);
  return rendered;
}

@end
