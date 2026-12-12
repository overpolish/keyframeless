/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplate.h"

static NSString *const TextTemplateExtension = @"kftemplate";

NSNotificationName const TextTemplateLibraryDidChangeNotification = @"TextTemplateLibraryDidChange";

@implementation TextTemplateLibrary {
  NSURL *_bundled, *_user;
  NSArray<TextTemplate *> *_templates;
  // Each saved template's file, as read on the last reload.
  NSMapTable<TextTemplate *, NSURL *> *_savedFiles;
}

- (instancetype)initWithBundledDirectory:(NSURL *)bundled userDirectory:(NSURL *)user {
  if ((self = [super init])) {
    _bundled = bundled;
    _user = user;
    [self reload];
  }
  return self;
}

+ (instancetype)shared {
  static TextTemplateLibrary *shared;
  static dispatch_once_t once;
  dispatch_once(&once, ^{
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                          inDomains:NSUserDomainMask]
                         .firstObject;
    NSURL *user = [support URLByAppendingPathComponent:@"Keyframeless/Text Templates" isDirectory:YES];
    shared = [[self alloc] initWithBundledDirectory:[NSBundle bundleForClass:self].resourceURL userDirectory:user];
  });
  return shared;
}

static NSArray<TextTemplate *> *TextTemplatesIn(NSURL *directory, NSMapTable<TextTemplate *, NSURL *> *files) {
  NSMutableArray<TextTemplate *> *templates = [NSMutableArray array];
  if (!directory) return templates;
  NSArray<NSURL *> *contents = [NSFileManager.defaultManager contentsOfDirectoryAtURL:directory
                                                        includingPropertiesForKeys:nil
                                                                           options:NSDirectoryEnumerationSkipsHiddenFiles
                                                                             error:NULL];
  for (NSURL *file in contents) {
    if (![file.pathExtension isEqualToString:TextTemplateExtension]) continue;
    NSData *data = [NSData dataWithContentsOfURL:file];
    TextTemplate *read = data ? [TextTemplate templateWithData:data] : nil;
    if (!read) continue;
    [templates addObject:read];
    [files setObject:file forKey:read];
  }
  return templates;
}

- (void)reload {
  NSMapTable<TextTemplate *, NSURL *> *saved = [NSMapTable strongToStrongObjectsMapTable];
  NSArray<TextTemplate *> *bundled = [TextTemplatesIn(_bundled, nil)
      sortedArrayUsingComparator:^NSComparisonResult(TextTemplate *a, TextTemplate *b) {
        return [@(a.number) compare:@(b.number)];
      }];
  NSArray<TextTemplate *> *user = [TextTemplatesIn(_user, saved)
      sortedArrayUsingComparator:^NSComparisonResult(TextTemplate *a, TextTemplate *b) {
        return [a.name localizedStandardCompare:b.name];
      }];
  NSArray<TextTemplate *> *templates = [bundled arrayByAddingObjectsFromArray:user];
  @synchronized(self) {
    _templates = templates;
    _savedFiles = saved;
  }
}

- (NSArray<TextTemplate *> *)templates {
  @synchronized(self) {
    return _templates;
  }
}

- (TextTemplate *)templateWithNumber:(NSInteger)number {
  for (TextTemplate *candidate in self.templates)
    if (candidate.number == number) return candidate;
  return nil;
}

- (BOOL)saveTemplate:(TextTemplate *)textTemplate error:(NSError **)error {
  if (!_user || ![NSFileManager.defaultManager createDirectoryAtURL:_user
                                         withIntermediateDirectories:YES
                                                          attributes:nil
                                                               error:error])
    return NO;
  NSData *data = [NSJSONSerialization dataWithJSONObject:textTemplate.manifest
                                                 options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys
                                                   error:error];
  NSURL *file = [[_user URLByAppendingPathComponent:textTemplate.identifier]
      URLByAppendingPathExtension:TextTemplateExtension];
  if (!data || ![data writeToURL:file options:NSDataWritingAtomic error:error]) return NO;
  [self reload];
  [NSNotificationCenter.defaultCenter postNotificationName:TextTemplateLibraryDidChangeNotification object:self];
  return YES;
}

- (NSURL *)fileForTemplate:(TextTemplate *)textTemplate {
  @synchronized(self) {
    return [_savedFiles objectForKey:textTemplate];
  }
}

- (BOOL)canDeleteTemplate:(TextTemplate *)textTemplate {
  return [self fileForTemplate:textTemplate] != nil;
}

- (NSURL *)deleteTemplate:(TextTemplate *)textTemplate error:(NSError **)error {
  NSURL *file = [self fileForTemplate:textTemplate];
  if (!file) {
    if (error)
      *error = [NSError errorWithDomain:NSCocoaErrorDomain
                                   code:NSFileNoSuchFileError
                               userInfo:@{NSLocalizedDescriptionKey : @"Only saved templates can be deleted."}];
    return nil;
  }
  NSURL *trashed = nil;
  if (![NSFileManager.defaultManager trashItemAtURL:file resultingItemURL:&trashed error:error]) return nil;
  [self reload];
  [NSNotificationCenter.defaultCenter postNotificationName:TextTemplateLibraryDidChangeNotification object:self];
  return trashed ?: file;
}

@end
