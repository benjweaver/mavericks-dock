// Draws the pictures in mavericks-dock.js with the tweak's own Glass.h and
// prints them as base64. Run images.sh, not this file.
#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import "../Tweak/Glass.h"

static const CGFloat scale = 3;

// Core Graphics dithers gradients in 8-bit pictures, and that noise makes them
// ten times the size. So draw with 16 bits and round.
static void print(const char *name, CGSize size, void (^draw)(CGContextRef)) {
    size_t width = (size_t)(size.width * scale), height = (size_t)(size.height * scale);
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(NULL, width, height, 16, width * 8, space,
        (CGBitmapInfo)kCGImageAlphaPremultipliedLast | (CGBitmapInfo)kCGBitmapByteOrder16Host);
    CGContextTranslateCTM(context, 0, size.height * scale);
    CGContextScaleCTM(context, scale, -scale);
    draw(context);
    CGContextRef rounded = CGBitmapContextCreate(NULL, width, height, 8, width * 4, space,
                                                 (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    const uint16_t *from = CGBitmapContextGetData(context);
    uint8_t *to = CGBitmapContextGetData(rounded);
    for (size_t i = 0; i < width * height * 4; i++) to[i] = (uint8_t)((from[i] + 128) / 257);
    CGImageRef image = CGBitmapContextCreateImage(rounded);
    NSMutableData *png = [NSMutableData data];
    CGImageDestinationRef file = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)png, CFSTR("public.png"), 1, NULL);
    CGImageDestinationAddImage(file, image, NULL);
    CGImageDestinationFinalize(file);
    printf("  %s: \"%s\",\n", name, [png base64EncodedStringWithOptions:0].UTF8String);
    CFRelease(file);
    CGImageRelease(image);
    CGContextRelease(rounded);
    CGContextRelease(context);
    CGColorSpaceRelease(space);
}

int main(void) {
    @autoreleasepool {
        // The slanted ends of a 400-point shelf, side by side. Between them the
        // glass is the same all the way, so the script stretches the middle.
        void (^ends)(CGContextRef, MDStyle, bool) = ^(CGContextRef c, MDStyle style, bool onlyTint) {
            for (int end = 0; end < 2; end++) {
                CGContextSaveGState(c);
                CGContextClipToRect(c, CGRectMake(end * 36, 0, 36, 56));
                CGRect shelf = CGRectMake(end * (72 - 400), 0, 400, 56);
                if (onlyTint) MDGlassTint(c, shelf, 0, 0, 0);
                else MDGlass(c, shelf, style);
                CGContextRestoreGState(c);
            }
        };
        print("mavericks", CGSizeMake(72, 56), ^(CGContextRef c) { ends(c, MDStyleMavericks, false); });
        print("darkMavericks", CGSizeMake(72, 56), ^(CGContextRef c) { ends(c, MDStyleDarkMavericks, false); });
        print("glassyMavericks", CGSizeMake(72, 56), ^(CGContextRef c) { ends(c, MDStyleGlassy, false); });
        // Only its transparency counts: the script gives it the color.
        print("glassTint", CGSizeMake(72, 56), ^(CGContextRef c) { ends(c, MDStyleGlassy, true); });
        // The glare crosses the whole shelf, so this one is stretched whole.
        print("classic", CGSizeMake(400, 50), ^(CGContextRef c) { MDGlass(c, CGRectMake(0, 0, 400, 50), MDStyleClassic); });
        // The panels of a Dock on the side. The corners stay, and the middle stretches.
        CGSize panel = CGSizeMake(72, 48);
        CGRect whole = { CGPointZero, panel };
        print("mavericksSide", panel, ^(CGContextRef c) { MDPanel(c, whole, MDStyleMavericks); });
        print("darkMavericksSide", panel, ^(CGContextRef c) { MDPanel(c, whole, MDStyleDarkMavericks); });
        print("glassyMavericksSide", panel, ^(CGContextRef c) { MDPanel(c, whole, MDStyleGlassy); });
        print("glassTintSide", panel, ^(CGContextRef c) { MDPanelTint(c, whole, 0, 0, 0); });
        print("classicSide", panel, ^(CGContextRef c) { MDPanel(c, whole, MDStyleClassic); });
        void (^fade)(CGContextRef, CGFloat) = ^(CGContextRef c, CGFloat strength) {
            const CGFloat colors[] = { 0, 0, 0, strength, 0, 0, 0, 0 };
            CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
            CGGradientRef gradient = CGGradientCreateWithColorComponents(space, colors, NULL, 2);
            CGContextDrawLinearGradient(c, gradient, CGPointZero, CGPointMake(0, 20), 0);
            CGGradientRelease(gradient);
            CGColorSpaceRelease(space);
        };
        print("mavericksFade", CGSizeMake(1, 20), ^(CGContextRef c) { fade(c, .32); });
        print("classicFade", CGSizeMake(1, 20), ^(CGContextRef c) { fade(c, .24); });
    }
    return 0;
}
