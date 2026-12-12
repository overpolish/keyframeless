/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplate.h"

#import "TextLookJSON.h"
#import "TextStrokeFont.h"

static NSString *const TextAlignmentNames[] = {@"left", @"centre", @"right"};
static NSString *const TextAnchorNames[] = {@"top", @"middle", @"bottom"};

NSDictionary<NSString *, id> *TextTemplateBaseStyle(void) {
  NSMutableDictionary *style = [[TextLook plain].JSONObject mutableCopy];
  [style addEntriesFromDictionary:@{
    @"font" : @"HelveticaNeue",
    @"textColor" : @"#ffffff",
    @"alignment" : @"centre",
    @"anchor" : @"middle",
    @"lineSpacing" : @0,
    @"tracking" : @0,
  }];
  return style;
}

BOOL TextTemplateMatches(TextTemplate *textTemplate, NSString *query) {
  NSString *haystack = [NSString stringWithFormat:@"%@ %@", textTemplate.name, textTemplate.summary];
  NSStringCompareOptions options = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
  for (NSString *word in [query componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet])
    if (word.length && [haystack rangeOfString:word options:options].location == NSNotFound) return NO;
  return YES;
}

// `overrides` over `base`, object by object, so a manifest can change one
// field of an effect; anything else it gives replaces the base's whole.
static NSDictionary *TextMerged(NSDictionary *base, NSDictionary *overrides) {
  NSMutableDictionary *merged = [base mutableCopy];
  [overrides enumerateKeysAndObjectsUsingBlock:^(id key, id value, BOOL *__unused stop) {
    if ([value isKindOfClass:NSDictionary.class] && [merged[key] isKindOfClass:NSDictionary.class])
      merged[key] = TextMerged(merged[key], value);
    else
      merged[key] = value;
  }];
  return merged;
}

static NSInteger TextNameIndex(id name, NSString *const *names, NSInteger fallback) {
  if ([name isEqual:@"center"]) name = @"centre";
  for (NSInteger i = 0; i < 3; ++i)
    if ([name isEqual:names[i]]) return i;
  return fallback;
}

static CGFloat TextStyleNumber(id value, CGFloat low, CGFloat high) {
  return [value isKindOfClass:NSNumber.class] && isfinite([value doubleValue]) ? MIN(MAX([value doubleValue], low), high)
                                                                                : 0;
}

@interface TextTemplate ()
@property(nonatomic, readwrite, copy, nullable) id fonts;
@end

// A font rule a manifest may give: "pen", or a list of family names.
static id TextFontRule(id fonts) {
  if ([fonts isEqual:@"pen"]) return fonts;
  if (![fonts isKindOfClass:NSArray.class]) return nil;
  for (id family in fonts)
    if (![family isKindOfClass:NSString.class]) return nil;
  return [fonts count] ? fonts : nil;
}

@implementation TextTemplate

+ (instancetype)templateWithManifest:(id)manifest {
  if (![manifest isKindOfClass:NSDictionary.class]) return nil;
  NSString *identifier = manifest[@"id"], *name = manifest[@"name"], *summary = manifest[@"summary"];
  NSNumber *number = manifest[@"number"];
  if (![identifier isKindOfClass:NSString.class] || !identifier.length || ![name isKindOfClass:NSString.class] ||
      ![number isKindOfClass:NSNumber.class] || number.integerValue <= 0)
    return nil;
  NSDictionary *overrides = [manifest[@"style"] isKindOfClass:NSDictionary.class] ? manifest[@"style"] : @{};
  NSDictionary *style = TextMerged(TextTemplateBaseStyle(), overrides);
  TextColour textColour = {1, 1, 1, 1};
  TextColourFromHex(style[@"textColor"], &textColour);
  NSString *font = [style[@"font"] isKindOfClass:NSString.class] ? style[@"font"] : @"HelveticaNeue";
  TextTemplate *made = [[self alloc] initWithIdentifier:identifier
                                   number:number.integerValue
                                     name:name
                                  summary:[summary isKindOfClass:NSString.class] ? summary : @""
                                 fontName:font
                               textColour:textColour
                                alignment:(TextAlignment)TextNameIndex(style[@"alignment"], TextAlignmentNames, 1)
                                   anchor:(TextAnchor)TextNameIndex(style[@"anchor"], TextAnchorNames, 1)
                              lineSpacing:TextStyleNumber(style[@"lineSpacing"], -4, 4)
                                 tracking:TextStyleNumber(style[@"tracking"], -100, 500)
                                     look:[TextLook lookWithJSONObject:style]];
  made.fonts = TextFontRule(manifest[@"fonts"]);
  return made;
}

- (NSArray<NSString *> *)fontFamilies {
  return [self.fonts isEqual:@"pen"] ? TextStrokeFont.families : self.fonts;
}

+ (instancetype)templateWithData:(NSData *)data {
  return [self templateWithManifest:[NSJSONSerialization JSONObjectWithData:data options:0 error:NULL]];
}

- (instancetype)initWithIdentifier:(NSString *)identifier
                            number:(NSInteger)number
                              name:(NSString *)name
                           summary:(NSString *)summary
                          fontName:(NSString *)fontName
                        textColour:(TextColour)textColour
                         alignment:(TextAlignment)alignment
                            anchor:(TextAnchor)anchor
                       lineSpacing:(CGFloat)lineSpacing
                          tracking:(CGFloat)tracking
                              look:(TextLook *)look {
  if ((self = [super init])) {
    _identifier = [identifier copy];
    _number = number;
    _name = [name copy];
    _summary = [summary copy];
    _fontName = [fontName copy];
    _textColour = textColour;
    _alignment = alignment;
    _anchor = anchor;
    _lineSpacing = lineSpacing;
    _tracking = tracking;
    _look = look;
  }
  return self;
}

- (NSDictionary<NSString *, id> *)manifest {
  NSMutableDictionary *style = [self.look.JSONObject mutableCopy];
  [style addEntriesFromDictionary:@{
    @"font" : self.fontName,
    @"textColor" : TextHexFromColour(self.textColour),
    @"alignment" : TextAlignmentNames[MIN(MAX(self.alignment, 0), 2)],
    @"anchor" : TextAnchorNames[MIN(MAX(self.anchor, 0), 2)],
    @"lineSpacing" : @(self.lineSpacing),
    @"tracking" : @(self.tracking),
  }];
  NSMutableDictionary *manifest = [@{
    @"formatVersion" : @1,
    @"id" : self.identifier,
    @"number" : @(self.number),
    @"name" : self.name,
    @"summary" : self.summary,
    @"style" : style,
  } mutableCopy];
  if (self.fonts) manifest[@"fonts"] = self.fonts;
  return manifest;
}

@end
