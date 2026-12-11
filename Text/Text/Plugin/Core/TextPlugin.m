/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextPlugin.h"

#import "TextParameters.h"
#import "TextRenderer.h"

static NSError *TextPluginError(NSString *description) {
  return [NSError errorWithDomain:FxPlugErrorDomain
                             code:kFxError_APIUnavailable
                         userInfo:@{NSLocalizedDescriptionKey : description}];
}

@implementation TextPlugin {
  __weak id<PROAPIAccessing> _apiManager;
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
  return [creation addStringParameterWithName:@"Text"
                                  parameterID:TextParameterString
                                 defaultValue:@"Text"
                               parameterFlags:kFxParameterFlag_DEFAULT] &&
         [creation addPointParameterWithName:@"Position"
                                 parameterID:TextParameterPosition
                                    defaultX:0.5
                                    defaultY:0.5
                              parameterFlags:kFxParameterFlag_DEFAULT];
}

// The render runs where parameters cannot be read, so the state carries the
// position, then the string as UTF-8.
typedef struct {
  double x, y;
} TextStatePosition;

- (BOOL)pluginState:(NSData *_Nonnull *_Nullable)pluginState
             atTime:(CMTime)renderTime
            quality:(FxQuality)qualityLevel
              error:(NSError **)error {
  id<FxParameterRetrievalAPI_v6> retrieval = [_apiManager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  NSString *text = nil;
  TextStatePosition position = {0.5, 0.5};
  if (!retrieval || ![retrieval getStringParameterValue:&text fromParameter:TextParameterString] ||
      ![retrieval getXValue:&position.x YValue:&position.y fromParameter:TextParameterPosition atTime:renderTime]) {
    if (error) *error = TextPluginError(@"The text parameters could not be read.");
    return NO;
  }
  NSMutableData *state = [NSMutableData dataWithBytes:&position length:sizeof(position)];
  [state appendData:[text ?: @"" dataUsingEncoding:NSUTF8StringEncoding]];
  *pluginState = state;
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
  TextStatePosition position = {0.5, 0.5};
  NSString *text = @"";
  if (pluginState.length >= sizeof(position)) {
    [pluginState getBytes:&position length:sizeof(position)];
    NSData *utf8 = [pluginState subdataWithRange:NSMakeRange(sizeof(position), pluginState.length - sizeof(position))];
    text = [[NSString alloc] initWithData:utf8 encoding:NSUTF8StringEncoding] ?: @"";
  }
  return TextRenderTile(text, CGPointMake(position.x, position.y), destinationImage, outError);
}

@end
