/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplateWrite.h"

#import "TextLookJSON.h"
#import "TextParameters.h"
#import "TextState.h"

TextTemplate *TextTemplateOfClip(id<PROAPIAccessing> manager, CMTime time, NSString *identifier, NSInteger number,
                                 NSString *name) {
  TextState *state = [TextState stateFromAPIManager:manager atTime:time];
  if (!state) return nil;
  TextStyle *style = state.style;
  return [[TextTemplate alloc] initWithIdentifier:identifier
                                           number:number
                                             name:name
                                          summary:@""
                                         fontName:style.fontName
                                       textColour:style.colour
                                        alignment:state.placement.alignment
                                           anchor:state.placement.anchor
                                      lineSpacing:style.size > 0 ? style.lineSpacing / style.size : 0
                                         tracking:style.tracking
                                             look:state.look];
}

BOOL TextWriteTemplate(TextTemplate *textTemplate, id<PROAPIAccessing> manager, CMTime time) {
  id<FxParameterSettingAPI_v5> set = [manager apiForProtocol:@protocol(FxParameterSettingAPI_v5)];
  id<FxParameterRetrievalAPI_v6> get = [manager apiForProtocol:@protocol(FxParameterRetrievalAPI_v6)];
  double size = 0;
  if (!set || !get || ![get getFloatValue:&size fromParameter:TextParameterSize atTime:time]) return NO;
  TextColour colour = textTemplate.textColour;
  BOOL wrote = [set setStringParameterValue:textTemplate.fontName toParameter:TextParameterFontName];
  wrote &= [set setRedValue:colour.red
                 greenValue:colour.green
                  blueValue:colour.blue
                 alphaValue:colour.alpha
                toParameter:TextParameterColour
                     atTime:time];
  wrote &= [set setIntValue:(int)textTemplate.alignment toParameter:TextParameterAlignment atTime:time];
  wrote &= [set setIntValue:(int)textTemplate.anchor toParameter:TextParameterAnchor atTime:time];
  wrote &= [set setFloatValue:textTemplate.lineSpacing * size toParameter:TextParameterLineSpacing atTime:time];
  wrote &= [set setFloatValue:textTemplate.tracking toParameter:TextParameterTracking atTime:time];
  wrote &= [set setStringParameterValue:textTemplate.look.JSONString toParameter:TextParameterLook];
  wrote &= [set setIntValue:(int)textTemplate.number toParameter:TextParameterTemplate atTime:time];
  wrote &= [set setBoolValue:textTemplate.look.words.reveal toParameter:TextParameterWordByWord atTime:time];
  return wrote;
}
