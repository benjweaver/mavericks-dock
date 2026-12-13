#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>

// Reflect a sprite's movement across the horizontal line at the icon's base.
// The image itself is flipped. The gradient stays fixed to the glass.
static inline CGAffineTransform MDMirrorPose(CGAffineTransform pose, CGFloat dx, CGFloat dy) {
    return CGAffineTransformMake(pose.a, -pose.b, pose.c, -pose.d, dx, -dy);
}

static inline CGFloat MDVisibility(CGFloat verticalOffset, CGFloat depth) {
    return depth > 0 ? fmax(0, 1 - fabs(verticalOffset) / (2 * depth)) : 0;
}
