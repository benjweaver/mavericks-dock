#import <AppKit/AppKit.h>
#import "../Tweak/Glass.h"

static void gradient(NSRect rect, int a, int b) {
    NSColor *(^color)(int) = ^NSColor *(int hex) {
        return [NSColor colorWithSRGBRed:(hex>>16)/255. green:((hex>>8)&255)/255. blue:(hex&255)/255. alpha:1];
    };
    [[[NSGradient alloc] initWithStartingColor:color(a) endingColor:color(b)] drawInRect:rect angle:90];
}
static void tile(CGContextRef c, int index, double x, double y) {
    CGContextSaveGState(c);
    CGContextTranslateCTM(c,x,y);
    NSRect r = NSMakeRect(-32,-32,64,64);
    NSBezierPath *mask = [NSBezierPath bezierPathWithRoundedRect:r xRadius:15 yRadius:15];
    [mask addClip];
    int tops[] = {0x89faba,0x76dfff,0xff9964,0xcd96ff};
    int bottoms[] = {0x039876,0x1354dc,0xe52254,0x6720dc};
    gradient(r,tops[index],bottoms[index]);
    [[NSColor colorWithWhite:1 alpha:.25] setFill];
    [[NSBezierPath bezierPathWithOvalInRect:NSMakeRect(-60,-65,120,66)] fill];
    NSString *symbol = @[@"bubble.left.fill",@"paperplane.fill",@"music.note",@"moon.stars.fill"][index];
    NSImage *glyph = [NSImage imageWithSystemSymbolName:symbol accessibilityDescription:nil];
    NSSize size = glyph.size;
    double scale = 43/MAX(size.width,size.height);
    double w = size.width*scale, h = size.height*scale;
    CGContextBeginTransparencyLayer(c,NULL);
    [glyph drawInRect:NSMakeRect(-w/2,-h/2,w,h) fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1 respectFlipped:YES hints:nil];
    [NSColor.whiteColor setFill];
    NSRectFillUsingOperation(r,NSCompositingOperationSourceIn);
    CGContextEndTransparencyLayer(c);
    [[NSColor colorWithWhite:1 alpha:.55] setStroke];
    [mask stroke];
    CGContextRestoreGState(c);
}

static void render(NSString *file, int width, int height, BOOL classic, BOOL icon) {
    NSBitmapImageRep *bitmap = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL pixelsWide:width pixelsHigh:height bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
    CGContextRef c = [NSGraphicsContext graphicsContextWithBitmapImageRep:bitmap].CGContext;
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithCGContext:c flipped:YES];
    CGContextTranslateCTM(c,0,height);
    CGContextScaleCTM(c,width/400.,-width/400.);
    double h = 400.*height/width;
    NSRect r = NSMakeRect(0,0,400,h);
    if (icon) [[NSBezierPath bezierPathWithRoundedRect:r xRadius:89 yRadius:89] addClip];
    gradient(r,0x061838,0x008da5);
    for (int i=0;i<35;i++) {
        NSBezierPath *wave = NSBezierPath.bezierPath;
        [wave moveToPoint:NSMakePoint(-10,h*.66+i*3)];
        [wave curveToPoint:NSMakePoint(420,h*.09+i*4) controlPoint1:NSMakePoint(150,h*.88+i*2) controlPoint2:NSMakePoint(240,h*.15+i*6)];
        [wave lineToPoint:NSMakePoint(420,h+5)];
        [wave lineToPoint:NSMakePoint(-10,h+5)];
        [[NSColor colorWithSRGBRed:0 green:.86-i*.021 blue:.9-i*.014 alpha:.16] setFill];
        [wave fill];
    }
    CGContextTranslateCTM(c,200,h*.54);
    if (icon) CGContextScaleCTM(c,1.15,1.15);
    int count = icon ? 3 : 4;
    double span = icon ? 320 : 362;
    MDGlass(c,CGRectMake(-span/2,classic ? 0 : -5,span,classic ? 49 : 53),classic ? MDStyleClassic : MDStyleMavericks);
    for (int i=0;i<count;i++) {
        double x = (i-(count-1)*.5)*82;
        CGContextSaveGState(c);
        CGContextClipToRect(c,CGRectMake(x-32,26,64,classic?21:19));
        CGContextTranslateCTM(c,0,52);
        CGContextScaleCTM(c,1,-1);
        CGContextSetAlpha(c,.16);
        CGContextBeginTransparencyLayer(c,NULL);
        tile(c,i,x,-6);
        CGContextEndTransparencyLayer(c);
        CGContextRestoreGState(c);
        if (classic) {
            NSString *title = @[@"Chat",@"Mail",@"Music",@"Sleep"][i];
            NSShadow *shadow = [NSShadow new];
            shadow.shadowColor = NSColor.blackColor;
            shadow.shadowOffset = NSMakeSize(0,-1);
            NSDictionary *attrs = @{NSFontAttributeName:[NSFont fontWithName:@"HelveticaNeue-Bold" size:12],
                                    NSForegroundColorAttributeName:NSColor.whiteColor,
                                    NSShadowAttributeName:shadow};
            [title drawAtPoint:NSMakePoint(x-[title sizeWithAttributes:attrs].width/2,29) withAttributes:attrs];
        } else if (!icon && (i==0 || i==2)) {
            [NSColor.whiteColor setFill];
            NSRectFill(NSMakeRect(x-5,45,10,3));
        }
        double y = icon && i==1 ? -48 : -6;
        CGContextSaveGState(c);
        CGContextSetShadowWithColor(c,CGSizeMake(0,-2),4,NSColor.blackColor.CGColor);
        CGContextBeginTransparencyLayer(c,NULL);
        tile(c,i,x,y);
        CGContextEndTransparencyLayer(c);
        CGContextRestoreGState(c);
    }
    [NSGraphicsContext.currentContext flushGraphics];
    if (![[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:file atomically:YES]) abort();
    NSGraphicsContext.currentContext = nil;
}
int main(void) {
    @autoreleasepool {
        render(@"Artwork/icon.png",1024,1024,NO,YES);
        render(@"Depiction/art/header.png",1290,806,NO,NO);
        render(@"Depiction/art/banner.png",789,444,NO,NO);
        render(@"Artwork/mavericks.png",1200,480,NO,NO);
        render(@"Artwork/classic.png",1200,480,YES,NO);
        for(int i=1;i<=3;i++) {
            NSString *suffix = i==1 ? @"" : [NSString stringWithFormat:@"@%dx",i];
            render([NSString stringWithFormat:@"Preferences/Resources/icon%@.png",suffix],29*i,29*i,NO,YES);
        }
    }
}
