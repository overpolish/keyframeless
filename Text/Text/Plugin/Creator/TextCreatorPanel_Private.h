/*
 * SPDX-FileCopyrightText: 2026 overpolish
 * SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
 */

#pragma once

#import "TextCreatorPanel.h"

NS_ASSUME_NONNULL_BEGIN

// The row builders the panel's sections share. Each row writes the model
// through its block and reports the change.
@interface TextCreatorPanel ()
@property(nonatomic, readonly) TextCreatorModel *model;
- (void)add:(NSView *)row;
- (void)addGap;
- (void)changed;
- (void)slider:(NSString *)label
       minimum:(double)minimum
       maximum:(double)maximum
        suffix:(NSString *)suffix
        digits:(NSUInteger)digits
         value:(double)value
        change:(void (^)(TextCreatorModel *model, double value))change;
- (void)colour:(NSString *)label value:(TextColour)value change:(void (^)(TextCreatorModel *model, TextColour colour))change;
- (void)switchNamed:(NSString *)title value:(BOOL)value change:(void (^)(TextCreatorModel *model, BOOL on))change;
// Rebuilds every row from the model.
- (void)build;
@end

@interface TextCreatorPanel (Layers)
// The stack, front first, each layer under a heading that moves or removes
// it, then a pop-up that adds one.
- (void)addLayerRows;
@end

@interface TextCreatorPanel (Accent)
// How the words fall into lines, and a staircase's step.
- (void)addArrangementRows;
// The accent's switch, face, size and colour.
- (void)addAccentRows;
// Words coming on as said, how many show, and the said word's colour.
- (void)addWordRows;
@end

NS_ASSUME_NONNULL_END
