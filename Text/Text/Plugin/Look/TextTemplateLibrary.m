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

static NSArray<TextTemplate *> *TextTemplatesIn(NSURL *directory) {
  NSMutableArray<TextTemplate *> *templates = [NSMutableArray array];
  if (!directory) return templates;
  NSArray<NSURL *> *files = [NSFileManager.defaultManager contentsOfDirectoryAtURL:directory
                                                        includingPropertiesForKeys:nil
                                                                           options:NSDirectoryEnumerationSkipsHiddenFiles
                                                                             error:NULL];
  for (NSURL *file in files) {
    if (![file.pathExtension isEqualToString:TextTemplateExtension]) continue;
    NSData *data = [NSData dataWithContentsOfURL:file];
    TextTemplate *read = data ? [TextTemplate templateWithData:data] : nil;
    if (read) [templates addObject:read];
  }
  return templates;
}

- (void)reload {
  NSArray<TextTemplate *> *bundled = [TextTemplatesIn(_bundled)
      sortedArrayUsingComparator:^NSComparisonResult(TextTemplate *a, TextTemplate *b) {
        return [@(a.number) compare:@(b.number)];
      }];
  NSArray<TextTemplate *> *user = [TextTemplatesIn(_user)
      sortedArrayUsingComparator:^NSComparisonResult(TextTemplate *a, TextTemplate *b) {
        return [a.name localizedStandardCompare:b.name];
      }];
  NSArray<TextTemplate *> *templates = [bundled arrayByAddingObjectsFromArray:user];
  @synchronized(self) {
    _templates = templates;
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

@end
