/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#import "ICFontCatalog.h"

static const NSInteger ICRegularWeight = 5;

@implementation ICFontFace
- (instancetype)initWithPostScriptName:(NSString *)postScriptName
                             styleName:(NSString *)styleName
                            familyName:(NSString *)familyName
                                weight:(NSInteger)weight
                                italic:(BOOL)italic {
  if ((self = [super init])) {
    _postScriptName = [postScriptName copy];
    _styleName = [styleName copy];
    _familyName = [familyName copy];
    _weight = weight;
    _italic = italic;
  }
  return self;
}
@end

@implementation ICFontCatalog {
  NSDictionary<NSString *, NSArray<ICFontFace *> *> *_families;
  NSDictionary<NSString *, ICFontFace *> *_faces;
}

+ (ICFontCatalog *)installed {
  static ICFontCatalog *catalog;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSFontManager *manager = NSFontManager.sharedFontManager;
    NSMutableArray<ICFontFace *> *faces = [NSMutableArray array];
    for (NSString *family in manager.availableFontFamilies) {
      if ([family hasPrefix:@"."]) continue;
      // Each member is its PostScript name, style name, weight and traits.
      for (NSArray *member in [manager availableMembersOfFontFamily:family] ?: @[]) {
        if (member.count < 4 || ![member[0] isKindOfClass:NSString.class] || ![member[1] isKindOfClass:NSString.class])
          continue;
        NSFontTraitMask traits = [member[3] unsignedIntegerValue];
        [faces addObject:[[ICFontFace alloc] initWithPostScriptName:member[0]
                                                          styleName:member[1]
                                                         familyName:family
                                                             weight:[member[2] integerValue]
                                                             italic:(traits & NSItalicFontMask) != 0]];
      }
    }
    catalog = [[ICFontCatalog alloc] initWithFaces:faces];
  });
  return catalog;
}

- (instancetype)initWithFaces:(NSArray<ICFontFace *> *)faces {
  if ((self = [super init])) {
    NSMutableDictionary<NSString *, NSMutableArray<ICFontFace *> *> *families = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, ICFontFace *> *byName = [NSMutableDictionary dictionary];
    for (ICFontFace *face in faces) {
      NSMutableArray *members = families[face.familyName];
      if (!members) families[face.familyName] = members = [NSMutableArray array];
      [members addObject:face];
      byName[face.postScriptName] = face;
    }
    _families = [families copy];
    _faces = [byName copy];
    _familyNames = [families.allKeys sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
  }
  return self;
}

- (NSArray<ICFontFace *> *)facesOfFamily:(NSString *)familyName {
  return _families[familyName] ?: @[];
}

- (ICFontFace *)faceNamed:(NSString *)postScriptName {
  return _faces[postScriptName];
}

- (ICFontFace *)faceInFamily:(NSString *)familyName matching:(ICFontFace *)face {
  NSInteger weight = face ? face.weight : ICRegularWeight;
  BOOL italic = face ? face.italic : NO;
  ICFontFace *best = nil;
  NSInteger bestScore = NSIntegerMax;
  for (ICFontFace *candidate in [self facesOfFamily:familyName]) {
    // A slant mismatch outweighs any weight difference on the 0 to 15 scale.
    NSInteger score = labs(candidate.weight - weight) + (candidate.italic == italic ? 0 : 100);
    if (score < bestScore) {
      best = candidate;
      bestScore = score;
    }
  }
  return best;
}

@end
