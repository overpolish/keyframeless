/* SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 */
#import "KFKeyposeMenu.h"

void KFKeyposeEdges(KFPose *keypose, BOOL first, BOOL isSwitch, ICKeyframeEdge *arrival, ICKeyframeEdge *departure) {
  ICKeyframeEdge in = ICKeyframeEdgeRound;
  if (first) in = ICKeyframeEdgePoint;
  else if (isSwitch || keypose.timing.duration <= 0) in = ICKeyframeEdgeSquare;
  else if (keypose.easing == MTEasingLinear) in = ICKeyframeEdgePoint;
  else if (keypose.easing == MTEasingSpring) in = ICKeyframeEdgeSpring;
  else if (keypose.easing == MTEasingBounce) in = ICKeyframeEdgeBounce;
  ICKeyframeEdge out = ICKeyframeEdgeSquare;
  if (!isSwitch && keypose.addedMotion == MTAddedMotionWave) out = ICKeyframeEdgeWave;
  else if (!isSwitch && keypose.addedMotion == MTAddedMotionWiggle) out = ICKeyframeEdgeWiggle;
  else if (!isSwitch && keypose.addedMotion == MTAddedMotionHandheld) out = ICKeyframeEdgeHandheld;
  *arrival = in;
  *departure = out;
}
