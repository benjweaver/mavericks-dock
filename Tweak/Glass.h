#pragma once
#include <CoreGraphics/CoreGraphics.h>
#include <stdbool.h>

typedef enum { MDStyleMavericks, MDStyleDarkMavericks, MDStyleClassic } MDStyle;

// Coordinates are in points with the origin at the top left.
static inline void MDGlass(CGContextRef c, CGRect r, MDStyle style) {
    const bool classic = style == MDStyleClassic, dark = style == MDStyleDarkMavericks;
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
    const CGFloat smoke[] = {
        .55,.56,.57,.44, .26,.27,.28,.54, .14,.15,.16,.86,
        .12,.13,.14,.88, .23,.24,.25,.92
    };
    const CGFloat stops[] = {0,.025,.33,.95,1};
    CGGradientRef plane = CGGradientCreateWithColorComponents(space, classic ? smoke : dark ? night : glass, stops, 5);
    CGPoint corners[] = {{inset,.5},{w-inset,.5},{w,h-rim},{0,h-rim}};
    CGContextAddLines(c,corners,4);
    CGContextClosePath(c);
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
    CGContextAddLines(c,corners,4);
    CGContextClosePath(c);
    CGContextSetLineWidth(c,.8);
    CGContextSetRGBStrokeColor(c,1,1,1,classic ? .09 : dark ? .14 : .25);
    CGContextStrokePath(c);
    const CGFloat edge[] = {.93,.95,.98,.86, .64,.68,.73,.92, .63,.67,.72,.97, .71,.74,.77,.95};
    const CGFloat nightEdge[] = {.62,.65,.70,.88, .37,.39,.43,.93, .33,.35,.39,.97, .42,.44,.48,.95};
    CGGradientRef lip = CGGradientCreateWithColorComponents(space,dark ? nightEdge : edge,NULL,4);
    CGContextDrawLinearGradient(c,lip,CGPointMake(0,h-rim),CGPointMake(0,h),0);
    CGGradientRelease(lip);
    CGGradientRelease(plane);
    CGColorSpaceRelease(space);
    CGContextRestoreGState(c);
}
