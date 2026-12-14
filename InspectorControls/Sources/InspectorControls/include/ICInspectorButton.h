/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

static const CGFloat ICInspectorButtonHeight = 22;

// The inspector's on-off button: a small push button lit in the host's accent
// only while on. A bezel colour tints a push button whatever its state, so the
// button sets it as its state changes, by a click or by the host.
@interface ICInspectorButton : NSButton
@end

// An ICInspectorButton with an icon or a title. Every on-off button in a row
// is made here, so their bezels draw alike and line up on the value edge; a
// segmented control draws past its frame in Final Cut Pro and divides
// selected segments in the system accent (docs/host/inspector.md).
NSButton *ICMakeInspectorButton(NSImage *_Nullable image, NSString *_Nullable title, id _Nullable target, SEL _Nullable action);

NS_ASSUME_NONNULL_END
