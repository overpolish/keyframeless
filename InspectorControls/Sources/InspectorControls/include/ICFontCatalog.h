/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */
#pragma once
#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

// One face of a font family, named the way a document stores it.
@interface ICFontFace : NSObject
- (instancetype)initWithPostScriptName:(NSString *)postScriptName
                             styleName:(NSString *)styleName
                            familyName:(NSString *)familyName
                                weight:(NSInteger)weight
                                italic:(BOOL)italic;
@property(nonatomic, readonly, copy) NSString *postScriptName;
@property(nonatomic, readonly, copy) NSString *styleName;
@property(nonatomic, readonly, copy) NSString *familyName;
// NSFontManager's 0 to 15 scale, where 5 is regular and 9 bold.
@property(nonatomic, readonly) NSInteger weight;
@property(nonatomic, readonly) BOOL italic;
@end

// The fonts a picker offers: families by name, each with its faces in the
// order the family lists them.
@interface ICFontCatalog : NSObject
// The fonts installed on this Mac, read once per process. Families whose
// names start with a dot are the system's private faces and are left out.
// A family macOS leaves out of its font lists, such as Courier, joins the
// first time one of its faces is asked for by name, so a stored face that
// loads is never shown as missing.
@property(class, nonatomic, readonly) ICFontCatalog *installed;
- (instancetype)initWithFaces:(NSArray<ICFontFace *> *)faces;
// Sorted the way Finder sorts names.
@property(nonatomic, readonly, copy) NSArray<NSString *> *familyNames;
- (NSArray<ICFontFace *> *)facesOfFamily:(NSString *)familyName;
- (nullable ICFontFace *)faceNamed:(NSString *)postScriptName;
// The face of `familyName` nearest to `face`, so changing family keeps the
// weight and slant where the new family has them: the same slant first, then
// the nearest weight. Without a face to match, the family's regular face.
- (nullable ICFontFace *)faceInFamily:(NSString *)familyName matching:(nullable ICFontFace *)face;
// A catalog of just the families named that this one holds or can load, for
// a picker limited to some fonts; a face outside them shows as missing.
- (ICFontCatalog *)catalogOfFamilies:(NSArray<NSString *> *)familyNames;
@end

NS_ASSUME_NONNULL_END
