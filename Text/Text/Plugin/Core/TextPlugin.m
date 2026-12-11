/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextPlugin.h"

@import InspectorControls;
@import PluginHost;

#import "TextAlignmentRow.h"
#import "TextFontRow.h"
#import "TextParameters.h"
#import "TextRenderer.h"
#import "TextState.h"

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

- (instancetype)initWithAPIManager:(id<PROAPIAccessing>)apiManager {
  if ((self = [super init])) _apiManager = apiManager;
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

- (BOOL)addParametersWithError:(NSError **)error {
  id<FxParameterCreationAPI_v5> creation = [_apiManager apiForProtocol:@protocol(FxParameterCreationAPI_v5)];
  if (!creation) {
    if (error) *error = TextPluginError(@"The host offers no parameter creation API.");
    return NO;
  }
  // The Keyframeless mark heads the inspector.
  return KFAddCustomView(creation, TextParameterHeader) &&
         [creation addStringParameterWithName:@"Text"
                                  parameterID:TextParameterString
                                 defaultValue:@"Text"
                               parameterFlags:kFxParameterFlag_DEFAULT] &&
         KFAddCustomView(creation, TextParameterFontRow) &&
         KFAddHiddenString(creation, @"Font Name", TextParameterFontName, TextDefaultFontName) &&
         [creation addFloatSliderWithName:@"Size"
                              parameterID:TextParameterSize
                             defaultValue:100
                             parameterMin:TextSizeMinimum
                             parameterMax:TextSizeMaximum
                                sliderMin:8
                                sliderMax:400
                                    delta:1
                           parameterFlags:kFxParameterFlag_DEFAULT] &&
         KFAddCustomView(creation, TextParameterAlignmentRow) &&
         KFAddHiddenInt(creation, @"Alignment", TextParameterAlignment, TextAlignmentCentre, TextAlignmentLeft,
                        TextAlignmentRight) &&
         KFAddHiddenInt(creation, @"Anchor", TextParameterAnchor, TextAnchorMiddle, TextAnchorTop, TextAnchorBottom) &&
         [creation addFloatSliderWithName:@"Line Spacing"
                              parameterID:TextParameterLineSpacing
                             defaultValue:0
                             parameterMin:TextLineSpacingMinimum
                             parameterMax:TextLineSpacingMaximum
                                sliderMin:-100
                                sliderMax:300
                                    delta:1
                           parameterFlags:kFxParameterFlag_DEFAULT] &&
         [creation addFloatSliderWithName:@"Tracking"
                              parameterID:TextParameterTracking
                             defaultValue:0
                             parameterMin:-100
                             parameterMax:500
                                sliderMin:-20
                                sliderMax:100
                                    delta:0.5
                           parameterFlags:kFxParameterFlag_DEFAULT] &&
         [creation addFloatSliderWithName:@"Width"
                              parameterID:TextParameterWidth
                             defaultValue:0
                             parameterMin:0
                             parameterMax:TextWidthMaximum
                                sliderMin:0
                                sliderMax:3840
                                    delta:1
                           parameterFlags:kFxParameterFlag_DEFAULT] &&
         [creation addColorParameterWithName:@"Color"
                                 parameterID:TextParameterColour
                                  defaultRed:1
                                defaultGreen:1
                                 defaultBlue:1
                                defaultAlpha:1
                              parameterFlags:kFxParameterFlag_DEFAULT] &&
         [creation addPointParameterWithName:@"Position"
                                 parameterID:TextParameterPosition
                                    defaultX:0.5
                                    defaultY:0.5
                              parameterFlags:kFxParameterFlag_DEFAULT];
}

- (NSView *)createViewForParameterID:(UInt32)parameterID {
  if (parameterID == TextParameterHeader) {
    NSString *path = [[NSBundle bundleForClass:self.class] pathForResource:@"inspector-logo" ofType:@"png"];
    return [[ICInspectorHeader alloc] initWithLogo:path ? [[NSImage alloc] initWithContentsOfFile:path] : nil];
  }
  if (parameterID != TextParameterFontRow && parameterID != TextParameterAlignmentRow) return nil;
  if (!_inspectorClock) _inspectorClock = [[KFInspectorClock alloc] initWithManager:_apiManager];
  if (parameterID == TextParameterAlignmentRow)
    return [[TextAlignmentRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
  return [[TextFontRow alloc] initWithAPIManager:_apiManager clock:_inspectorClock];
}

// The rows' parameters hold no values of their own (KFAddCustomView), but the
// host decodes every custom parameter through this table.
- (NSSet<Class> *)classesForCustomParameterID:(UInt32)parameterID {
  BOOL row = parameterID == TextParameterHeader || parameterID == TextParameterFontRow ||
             parameterID == TextParameterAlignmentRow;
  return row ? [NSSet setWithObject:NSNumber.class] : [NSSet set];
}

- (BOOL)pluginState:(NSData *_Nonnull *_Nullable)pluginState
             atTime:(CMTime)renderTime
            quality:(FxQuality)qualityLevel
              error:(NSError **)error {
  TextState *state = [TextState stateFromAPIManager:_apiManager atTime:renderTime];
  NSData *data = state.data;
  if (!data) {
    if (error) *error = TextPluginError(@"The text parameters could not be read.");
    return NO;
  }
  *pluginState = data;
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

// A generator has no inputs, so the host never asks; answering with the tile
// itself keeps the request harmless if it does.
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
  TextState *state = [TextState stateWithData:pluginState];
  if (!state) {
    if (outError) *outError = TextPluginError(@"The render received no readable text state.");
    return NO;
  }
  return TextRenderTile(state, destinationImage, outError);
}

@end
