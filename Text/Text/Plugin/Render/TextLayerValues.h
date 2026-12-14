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
// light. While words come on as they are said, each plays the Word by Word or
// in tracks itself, so the lanes take only the hold and out tracks.
NSMutableData *TextLayerLanes(SSShader *shader, TextLayer *layer, const simd_float4 *host, TextScene *scene);

// The factors a layer's controls take at each word, which `wordValue` applies
// to the lanes' values (TextShaderHost.h): one column per word, one row per
// control as the shutter closed, then one per control as it opened. Each word
// plays the layer's Word by Word tracks from when it is said, or, with none,
// its in tracks while words come on as they are said; otherwise every factor
// is 1, and one shared texel with no rows stands for them.
id<MTLTexture> _Nullable TextLayerWordFactors(id<MTLDevice> device, SSShader *shader, TextLayer *layer,
                                              TextScene *scene);

NS_ASSUME_NONNULL_END
