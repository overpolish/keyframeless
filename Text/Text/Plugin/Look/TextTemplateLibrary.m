/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#import "TextTemplate.h"

#import <fcntl.h>
#import <unistd.h>

static NSString *const TextTemplateExtension = @"kftemplate";
// How long the user directory has to stay still before it is read again, so
// a Finder copy or a restore from the Trash reloads once.
static const double TextTemplateSettleSeconds = 0.25;

NSNotificationName const TextTemplateLibraryDidChangeNotification = @"TextTemplateLibraryDidChange";

@implementation TextTemplateLibrary {
  NSURL *_bundled, *_user;
  NSArray<TextTemplate *> *_templates;
  // Each saved template's file, as read on the last reload.
  NSMapTable<TextTemplate *, NSURL *> *_savedFiles;
  // The user directory's watch and the queue it reports on. `_changes`
  // counts reports so only the last of a burst reloads.
  dispatch_queue_t _watchQueue;
  dispatch_source_t _watch;
  NSUInteger _changes;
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

- (void)watchSavedTemplates {
  if (!_user) return;
  @synchronized(self) {
    if (_watchQueue) return;
    _watchQueue = dispatch_queue_create("Text template folder", DISPATCH_QUEUE_SERIAL);
  }
  dispatch_async(_watchQueue, ^{
    [self startWatching];
  });
}

// Runs on the watch queue. The directory may itself be removed or renamed,
// so then the watch is made again on a fresh one.
- (void)startWatching {
  [NSFileManager.defaultManager createDirectoryAtURL:_user withIntermediateDirectories:YES attributes:nil error:NULL];
  int folder = open(_user.fileSystemRepresentation, O_EVTONLY);
  if (folder < 0) return;
  dispatch_source_t watch = dispatch_source_create(
      DISPATCH_SOURCE_TYPE_VNODE, (uintptr_t)folder,
      DISPATCH_VNODE_WRITE | DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE, _watchQueue);
  __weak TextTemplateLibrary *weakSelf = self;
  dispatch_source_set_event_handler(watch, ^{
    TextTemplateLibrary *library = weakSelf;
    if (!library) return;
    BOOL gone = dispatch_source_get_data(watch) & (DISPATCH_VNODE_DELETE | DISPATCH_VNODE_RENAME | DISPATCH_VNODE_REVOKE);
    if (gone) {
      dispatch_source_cancel(watch);
      [library startWatching];
    }
    [library folderChanged];
  });
  dispatch_source_set_cancel_handler(watch, ^{
    close(folder);
  });
  _watch = watch;
  dispatch_resume(watch);
}

- (void)folderChanged {
  NSUInteger change = ++_changes;
  __weak TextTemplateLibrary *weakSelf = self;
  dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(TextTemplateSettleSeconds * NSEC_PER_SEC)), _watchQueue, ^{
    TextTemplateLibrary *library = weakSelf;
    if (!library || change != library->_changes) return;
    NSArray *before = [library.templates valueForKey:@"manifest"];
    [library reload];
    if ([before isEqual:[library.templates valueForKey:@"manifest"]]) return;
    dispatch_async(dispatch_get_main_queue(), ^{
      [NSNotificationCenter.defaultCenter postNotificationName:TextTemplateLibraryDidChangeNotification object:library];
    });
  });
}

@end
