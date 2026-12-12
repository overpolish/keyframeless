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

// A face NSFontManager does not list, described from the font itself.
static ICFontFace *ICFaceOfFont(NSFont *font, NSString *family) {
  NSString *style = [font.fontDescriptor objectForKey:NSFontFaceAttribute] ?: font.displayName ?: font.fontName;
  NSFontTraitMask traits = [NSFontManager.sharedFontManager traitsOfFont:font];
  return [[ICFontFace alloc] initWithPostScriptName:font.fontName
                                          styleName:style
                                         familyName:family
                                             weight:[NSFontManager.sharedFontManager weightOfFont:font]
                                             italic:(traits & NSItalicFontMask) != 0];
}

// The faces NSFontManager lists for a family: PostScript name, style name,
// weight and traits.
static NSArray<ICFontFace *> *ICInstalledFaces(NSString *family) {
  NSMutableArray<ICFontFace *> *faces = [NSMutableArray array];
  for (NSArray *member in [NSFontManager.sharedFontManager availableMembersOfFontFamily:family] ?: @[]) {
    if (member.count < 4 || ![member[0] isKindOfClass:NSString.class] || ![member[1] isKindOfClass:NSString.class])
      continue;
    NSFontTraitMask traits = [member[3] unsignedIntegerValue];
    [faces addObject:[[ICFontFace alloc] initWithPostScriptName:member[0]
                                                      styleName:member[1]
                                                     familyName:family
                                                         weight:[member[2] integerValue]
                                                         italic:(traits & NSItalicFontMask) != 0]];
  }
  return faces;
}

@implementation ICFontCatalog {
  NSMutableDictionary<NSString *, NSArray<ICFontFace *> *> *_families;
  NSMutableDictionary<NSString *, ICFontFace *> *_faces;
  NSArray<NSString *> *_sortedFamilies;
  // The installed catalog adds a family the first time a face from it is
  // asked for by name. macOS leaves some installed families, such as
  // Courier, out of every font list, yet loads their faces by name, so a
  // document can hold one the lists never offered.
  BOOL _resolvesUnlisted;
}

+ (ICFontCatalog *)installed {
  static ICFontCatalog *catalog;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSMutableArray<ICFontFace *> *faces = [NSMutableArray array];
    for (NSString *family in NSFontManager.sharedFontManager.availableFontFamilies)
      if (![family hasPrefix:@"."]) [faces addObjectsFromArray:ICInstalledFaces(family)];
    catalog = [[ICFontCatalog alloc] initWithFaces:faces];
    catalog->_resolvesUnlisted = YES;
  });
  return catalog;
}

- (instancetype)initWithFaces:(NSArray<ICFontFace *> *)faces {
  if ((self = [super init])) {
    _families = [NSMutableDictionary dictionary];
    _faces = [NSMutableDictionary dictionary];
    for (ICFontFace *face in faces) {
      _families[face.familyName] = [(_families[face.familyName] ?: @[]) arrayByAddingObject:face];
      _faces[face.postScriptName] = face;
    }
  }
  return self;
}

- (NSArray<NSString *> *)familyNames {
  @synchronized(self) {
    if (!_sortedFamilies)
      _sortedFamilies = [_families.allKeys sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
    return _sortedFamilies;
  }
}

- (NSArray<ICFontFace *> *)facesOfFamily:(NSString *)familyName {
  @synchronized(self) {
    return _families[familyName] ?: @[];
  }
}

- (ICFontFace *)faceNamed:(NSString *)postScriptName {
  @synchronized(self) {
    ICFontFace *face = _faces[postScriptName];
    if (face || !_resolvesUnlisted || !postScriptName.length) return face;
    NSFont *font = [NSFont fontWithName:postScriptName size:NSFont.systemFontSize];
    NSString *family = font.familyName;
    if (!family.length || [family hasPrefix:@"."]) return nil;
    // A face a plug-in registered for its process, such as a variable font's
    // named instance, can belong to a family the system already lists without
    // it; it joins that family rather than going missing.
    if (_families[family]) {
      if (![font.fontName isEqualToString:postScriptName]) return nil;
      ICFontFace *added = ICFaceOfFont(font, family);
      _families[family] = [_families[family] arrayByAddingObject:added];
      _faces[postScriptName] = added;
      return added;
    }
    NSArray<ICFontFace *> *faces = ICInstalledFaces(family);
    if (!faces.count) return nil;
    _families[family] = faces;
    for (ICFontFace *member in faces) _faces[member.postScriptName] = member;
    _sortedFamilies = nil;
    return _faces[postScriptName];
  }
}

- (ICFontCatalog *)catalogOfFamilies:(NSArray<NSString *> *)familyNames {
  NSMutableArray<ICFontFace *> *faces = [NSMutableArray array];
  for (NSString *family in familyNames) {
    NSArray<ICFontFace *> *members = [self facesOfFamily:family];
    [faces addObjectsFromArray:members.count ? members : ICInstalledFaces(family)];
  }
  return [[ICFontCatalog alloc] initWithFaces:faces];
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
