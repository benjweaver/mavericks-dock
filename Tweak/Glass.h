#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <stdbool.h>

typedef enum { MDStyleMavericks, MDStyleDarkMavericks, MDStyleGlassy, MDStyleClassic } MDStyle;

// The slanted top of the shelf, above its front edge.
static inline void MDGlassPath(CGContextRef c, CGFloat w, CGFloat h, CGFloat inset, CGFloat rim) {
    const CGPoint corners[] = {{inset,.5},{w-inset,.5},{w,h-rim},{0,h-rim}};
    CGContextAddLines(c,corners,4);
    CGContextClosePath(c);
}

// Coordinates are in points with the origin at the top left.
static inline void MDGlass(CGContextRef c, CGRect r, MDStyle style) {
    const bool classic = style == MDStyleClassic, dark = style == MDStyleDarkMavericks;
    const bool glassy = style == MDStyleGlassy;
    CGFloat w = r.size.width, h = r.size.height;
    CGFloat rim = classic ? 2 : 3;
    CGFloat inset = classic ? h*.22 : fmin(w * .085, h * .54);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, r.origin.x, r.origin.y);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    const CGFloat glass[] = {
        .84,.89,.93,.59, .76,.83,.88,.61, .80,.86,.90,.72,
        .89,.92,.94,.85, .96,.98,1,.91
    };
    const CGFloat night[] = {
        .46,.49,.53,.50, .25,.27,.30,.58, .16,.175,.20,.80,
        .18,.195,.22,.87, .33,.35,.38,.92
    };
    // Clear at the back, and smoked below the icons, where the names are.
    const CGFloat clear[] = {
        1,1,1,.26, 1,1,1,.10, .55,.57,.60,.16,
        .05,.06,.08,.84, .08,.09,.11,.80
    };
    const CGFloat smoke[] = {
        .55,.56,.57,.44, .26,.27,.28,.54, .14,.15,.16,.86,
        .12,.13,.14,.88, .23,.24,.25,.92
    };
    const CGFloat stops[] = {0,.025,.33,glassy ? .62 : .95,1};
    CGGradientRef plane = CGGradientCreateWithColorComponents(space, classic ? smoke : glassy ? clear : dark ? night : glass, stops, 5);
    MDGlassPath(c,w,h,inset,rim);
    CGContextSaveGState(c);
    CGContextClip(c);
    CGContextDrawLinearGradient(c,plane,CGPointZero,CGPointMake(0,h-rim),0);
    if (classic) {
        CGContextSetRGBFillColor(c,1,1,1,.025);
        CGPoint glare[] = {{0,0},{w,0},{w*.73,h},{0,h}};
        CGContextAddLines(c,glare,4);
        CGContextFillPath(c);
    }
    CGContextRestoreGState(c);
    MDGlassPath(c,w,h,inset,rim);
    CGContextSetLineWidth(c,glassy ? 1 : .8);
    CGContextSetRGBStrokeColor(c,1,1,1,classic ? .09 : glassy ? .50 : dark ? .14 : .25);
    CGContextStrokePath(c);
    const CGFloat edge[] = {.93,.95,.98,.86, .64,.68,.73,.92, .63,.67,.72,.97, .71,.74,.77,.95};
    const CGFloat nightEdge[] = {.62,.65,.70,.88, .37,.39,.43,.93, .33,.35,.39,.97, .42,.44,.48,.95};
    const CGFloat clearEdge[] = {1,1,1,.85, 1,1,1,.38, 1,1,1,.30, 1,1,1,.55};
    CGGradientRef lip = CGGradientCreateWithColorComponents(space,dark ? nightEdge : glassy ? clearEdge : edge,NULL,4);
    CGContextDrawLinearGradient(c,lip,CGPointMake(0,h-rim),CGPointMake(0,h),0);
    CGGradientRelease(lip);
    CGGradientRelease(plane);
    CGColorSpaceRelease(space);
    CGContextRestoreGState(c);
}

// The color of tinted icons, over a glassy shelf: strong at the back and on the
// edges, and weak below the icons, where the names are.
static inline void MDGlassTint(CGContextRef c, CGRect r, CGFloat red, CGFloat green, CGFloat blue) {
    CGFloat w = r.size.width, h = r.size.height, rim = 3, inset = fmin(w * .085, h * .54);
    CGContextSaveGState(c);
    CGContextTranslateCTM(c, r.origin.x, r.origin.y);
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    const CGFloat plane[] = {
        red,green,blue,.50, red,green,blue,.34, red,green,blue,.30,
        red,green,blue,.07, red,green,blue,.12
    };
    const CGFloat stops[] = {0,.025,.33,.62,1}, edge[] = {red,green,blue,.60, red,green,blue,.80};
    CGGradientRef top = CGGradientCreateWithColorComponents(space,plane,stops,5);
    CGGradientRef lip = CGGradientCreateWithColorComponents(space,edge,NULL,2);
    CGContextSaveGState(c);
    MDGlassPath(c,w,h,inset,rim);
    CGContextClip(c);
    CGContextDrawLinearGradient(c,top,CGPointZero,CGPointMake(0,h-rim),0);
    CGContextRestoreGState(c);
    MDGlassPath(c,w,h,inset,rim);
    CGContextSetLineWidth(c,1);
    CGContextSetRGBStrokeColor(c,red,green,blue,.55);
    CGContextStrokePath(c);
    CGContextDrawLinearGradient(c,lip,CGPointMake(0,h-rim),CGPointMake(0,h),0);
    CGGradientRelease(lip);
    CGGradientRelease(top);
    CGColorSpaceRelease(space);
    CGContextRestoreGState(c);
}

// A Dock on the side has no shelf in OS X Mavericks but a flat panel. It gets
// denser toward the edge of the screen, where the running lights are: that is on
// the right here, so mirror it for a Dock on the left.
static const CGFloat MDPanelRadius = 18;

static inline void MDPanelPath(CGContextRef c, CGRect r) {
    CGPathRef path = CGPathCreateWithRoundedRect(CGRectInset(r,.5,.5),MDPanelRadius-.5,MDPanelRadius-.5,NULL);
    CGContextAddPath(c,path);
    CGPathRelease(path);
}

static inline void MDPanelFill(CGContextRef c, CGRect r, const CGFloat colors[12], const CGFloat line[4]) {
    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    const CGFloat stops[] = {0,.7,1};
    CGGradientRef plane = CGGradientCreateWithColorComponents(space,colors,stops,3);
    CGContextSaveGState(c);
    MDPanelPath(c,r);
    CGContextClip(c);
    CGContextDrawLinearGradient(c,plane,r.origin,CGPointMake(CGRectGetMaxX(r),r.origin.y),0);
    CGContextRestoreGState(c);
    MDPanelPath(c,r);
    CGContextSetLineWidth(c,1);
    CGContextSetRGBStrokeColor(c,line[0],line[1],line[2],line[3]);
    CGContextStrokePath(c);
    CGGradientRelease(plane);
    CGColorSpaceRelease(space);
}

static inline void MDPanel(CGContextRef c, CGRect r, MDStyle style) {
    const CGFloat glass[] = {.80,.86,.90,.62, .84,.89,.93,.70, .93,.95,.97,.84};
    const CGFloat night[] = {.25,.27,.30,.60, .16,.175,.20,.76, .22,.235,.26,.86};
    const CGFloat clear[] = {1,1,1,.16, 1,1,1,.12, .30,.32,.35,.42};
    const CGFloat smoke[] = {.26,.27,.28,.56, .14,.15,.16,.80, .18,.19,.20,.88};
    const CGFloat pale[] = {1,1,1,.55}, dim[] = {1,1,1,.22}, bright[] = {1,1,1,.50}, faint[] = {1,1,1,.14};
    switch (style) {
        case MDStyleMavericks: MDPanelFill(c,r,glass,pale); break;
        case MDStyleDarkMavericks: MDPanelFill(c,r,night,dim); break;
        case MDStyleGlassy: MDPanelFill(c,r,clear,bright); break;
        case MDStyleClassic: MDPanelFill(c,r,smoke,faint); break;
    }
}

static inline void MDPanelTint(CGContextRef c, CGRect r, CGFloat red, CGFloat green, CGFloat blue) {
    const CGFloat plane[] = {red,green,blue,.34, red,green,blue,.30, red,green,blue,.50};
    const CGFloat line[] = {red,green,blue,.55};
    MDPanelFill(c,r,plane,line);
}
