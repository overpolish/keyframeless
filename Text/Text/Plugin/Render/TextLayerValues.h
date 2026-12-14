/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

@import Metal;
@import ShaderSupport;

#import "TextScene.h"
#import "TextShaderHost.h"

NS_ASSUME_NONNULL_BEGIN

// A layer's lanes: the host's `host` lanes, then each control's value, scaled
// by its factor at this moment (TextLayerMotion.h), a point moved from ems
// about the text box's centre into frame pixels and a colour into linear
// light. While words come on as they are said, they play the in tracks each,
// so the lanes take only the hold and out tracks.
NSMutableData *TextLayerLanes(SSShader *shader, TextLayer *layer, const simd_float4 *host, TextScene *scene);

// The factors a layer's controls take at each word, which `wordValue` applies
// to the lanes' values (TextShaderHost.h): one row per control, one column per
// word. Each word's Word by Word tracks play from when it comes on as it is
// said, or its in tracks where the look has no Word by Word motion
// (TextLook.h); with no such words, or no such tracks, every factor is 1 and
// one shared texel stands for them.
id<MTLTexture> _Nullable TextLayerWordFactors(id<MTLDevice> device, SSShader *shader, TextLayer *layer,
                                              TextScene *scene);

NS_ASSUME_NONNULL_END
