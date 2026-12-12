/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextLayout.h"
#import "TextLook.h"

NS_ASSUME_NONNULL_BEGIN

// A template: a named style a clip takes in one step. Its manifest gives only
// what it sets apart from the base style (TextTemplateBaseStyle), the way
// Screenwide's templates do:
//
//   {"formatVersion": 1, "id": "box", "number": 1, "name": "Box",
//    "summary": "White type in a dark box.", "fonts": "pen" (optional),
//    "style": {"font": "InstrumentSerif-Regular", "textColor": "#ffffff",
//              "alignment": "centre", "anchor": "middle", "lineSpacing": 0,
//              "tracking": 0, ...the look's fields (TextLookJSON.h)}}
//
// `number` names the template in a clip's Template parameter, which FCPXML
// exports where it drops strings; the bundled templates use small numbers and
// saved ones large random ones. Line Spacing is in ems, so a template keeps
// its proportions at any Size; Tracking is a percentage of the type size.
@interface TextTemplate : NSObject
+ (nullable instancetype)templateWithManifest:(nullable id)manifest;
+ (nullable instancetype)templateWithData:(NSData *)data;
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
                              look:(TextLook *)look NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
@property(nonatomic, readonly, copy) NSString *identifier;
@property(nonatomic, readonly) NSInteger number;
@property(nonatomic, readonly, copy) NSString *name;
@property(nonatomic, readonly, copy) NSString *summary;
@property(nonatomic, readonly, copy) NSString *fontName;
@property(nonatomic, readonly) TextColour textColour;
@property(nonatomic, readonly) TextAlignment alignment;
@property(nonatomic, readonly) TextAnchor anchor;
@property(nonatomic, readonly) CGFloat lineSpacing;
@property(nonatomic, readonly) CGFloat tracking;
@property(nonatomic, readonly) TextLook *look;
// The fonts the font picker offers with this template, from the manifest's
// "fonts": "pen" for every family with real pen strokes (TextStrokeFont.h),
// so a template that writes with a pen lands only on fonts that write well,
// or a list of family names. Nil, the default, offers every font.
@property(nonatomic, readonly, copy, nullable) id fonts;
@property(nonatomic, readonly, copy, nullable) NSArray<NSString *> *fontFamilies;
// The whole style written out, not only what differs from the base, so a
// saved template keeps its look if the base changes.
@property(nonatomic, readonly) NSDictionary<NSString *, id> *manifest;
@end

// Whether `textTemplate`'s name or summary holds every word of `query`,
// ignoring case and accents. An empty query matches everything.
BOOL TextTemplateMatches(TextTemplate *textTemplate, NSString *query);

// What every template starts from: Helvetica Neue in white, centred, with
// the plain look.
NSDictionary<NSString *, id> *TextTemplateBaseStyle(void);

// Posted on the library, on the main queue when the folder watch finds the
// change, after a template is saved or deleted, so galleries redraw.
extern NSNotificationName const TextTemplateLibraryDidChangeNotification;

// Where templates come from: the ones bundled with the plugin, then the ones
// saved by the user, one manifest file each with the extension
// "kftemplate".
@interface TextTemplateLibrary : NSObject
- (instancetype)initWithBundledDirectory:(nullable NSURL *)bundled userDirectory:(nullable NSURL *)user;
// The plugin's resources and ~/Library/Application Support/Keyframeless/Text
// Templates.
+ (instancetype)shared;
// Bundled and saved ones together by name, then number. Read again on
// reload.
@property(nonatomic, readonly, copy) NSArray<TextTemplate *> *templates;
- (void)reload;
- (nullable TextTemplate *)templateWithNumber:(NSInteger)number;
// Writes `textTemplate` to the user directory, replacing one with its
// identifier.
- (BOOL)saveTemplate:(TextTemplate *)textTemplate error:(NSError **)error;
// Whether `textTemplate` is one the user saved, read from the user
// directory. Bundled ones ship inside the signed plugin and stay.
- (BOOL)canDeleteTemplate:(TextTemplate *)textTemplate;
// Moves a saved template's file to the Trash, where it can be got back from,
// since no undo reaches a file, and answers where it went; nil when it could
// not. Clips styled from it keep their look, which each holds in its own Look
// parameter.
- (nullable NSURL *)deleteTemplate:(TextTemplate *)textTemplate error:(NSError **)error;
// Watches the user directory, creating it if need be, so templates that
// arrive or leave by other means, restored from the Trash, copied in, or
// saved from another clip's window, reload without a button. A burst of
// changes reloads once it settles, and the change notification is posted
// only when the templates differ. Calling it again does nothing.
- (void)watchSavedTemplates;
@end

NS_ASSUME_NONNULL_END
