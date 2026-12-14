#import "Shelf.h"
#import "Glass.h"
#import "Mirror.h"
#import <objc/runtime.h>

@interface NSObject (MDSpringBoard)
- (UIView *)backgroundView;
- (id)_background;
- (void)_setBackground:(id)background;
- (void)_applyGlass;
- (UIView *)_iconImageView;
- (UIImage *)iconImageSnapshot;
- (id)icon;
- (id)application;
- (id)processState;
- (BOOL)isRunning;
- (NSString *)displayName;
- (NSString *)displayNameForLocation:(NSString *)location;
- (NSString *)location;
- (UIView *)labelView;
- (NSString *)applicationBundleID;
- (BOOL)isEditing;
- (BOOL)isDragging;
- (BOOL)isShowingContextMenu;
@end

static NSHashTable<UIView *> *docks;
static NSMapTable<UIView *, UIView *> *owners;
// Only source views seen entering a Graviboard stage are tracked. Neither
// the stage nor the source icons should be kept alive by this lookup.
static NSMapTable<UIView *, UIView *> *pageSprites;
static BOOL enabled, classic, showLabels, reflections, bounce, restoringGlass;
static char shelfKey, pendingKey;
static NSString *const animationKey = @"dev.benjweaver.mavericksdock.bounce";

@interface MDReflection : UIView
@property(nonatomic, weak) UIView *source;
@property(nonatomic, weak) UIView *sprite;
@property(nonatomic) UIImageView *mirror;
@property(nonatomic) BOOL fromPage;
@property(nonatomic) CGFloat baseOffset;
@property(nonatomic) UIView *marker;
- (void)refreshLight;
@end

@implementation MDReflection
- (void)refreshLight {
    if (classic || !self.marker) return;
    id model = [self.source respondsToSelector:@selector(icon)] ? [self.source icon] : nil;
    id app = [model respondsToSelector:@selector(application)] ? [model application] : nil;
    id state = [app respondsToSelector:@selector(processState)] ? [app processState] : nil;
    self.marker.hidden = ![state respondsToSelector:@selector(isRunning)] || ![state isRunning];
}
@end

@interface MDShelf : UIView
@property(nonatomic, weak) UIView *stock;
@property(nonatomic) CADisplayLink *motion;
- (void)trackMotion;
- (void)updateMotion:(CADisplayLink *)sender;
@property(nonatomic) BOOL wasHidden;
@property(nonatomic) BOOL stockContainsIcons;
@property(nonatomic) id savedBackground;
@property(nonatomic) UIColor *savedBackgroundColor;
@property(nonatomic, copy) NSArray<UIView *> *icons;
@end

@implementation MDShelf
- (void)drawRect:(CGRect)rect {
    (void)rect;
    MDGlass(UIGraphicsGetCurrentContext(), self.bounds, classic);
}
- (void)stopMotion {
    [self.motion invalidate];
    self.motion = nil;
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) [self stopMotion];
}
- (void)trackMotion {
    if (self.motion || !self.window) return;
    self.motion = [CADisplayLink displayLinkWithTarget:self selector:@selector(updateMotion:)];
    [self.motion addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
}
- (void)updateMotion:(CADisplayLink *)sender {
    (void)sender;
    BOOL moving = NO;
    for (MDReflection *strip in self.subviews) {
        UIView *icon = strip.source;
        UIView *sprite = strip.sprite;
        if (strip.fromPage && (!icon || icon.alpha >= .01 || !sprite.window ||
                               sprite.window != self.window)) {
            [strip removeFromSuperview];
            continue;
        }
        CGFloat dx = 0, dy = 0;
        CGAffineTransform pose = CGAffineTransformIdentity;
        if (sprite.window && sprite.window == self.window && icon.alpha < .01) {
            CALayer *layer = sprite.layer.presentationLayer ?: sprite.layer;
            pose = layer.affineTransform;
            dx = pose.tx;
            dy = strip.baseOffset + pose.ty;
            if (strip.fromPage && fabs(dy) >= 2*strip.bounds.size.height) {
                strip.hidden = YES;
                moving = YES;
                continue;
            }
            moving = YES;
        } else if ([icon.layer animationForKey:animationKey]) {
            CALayer *layer = icon.layer.presentationLayer ?: icon.layer;
            dy = layer.position.y - icon.layer.position.y;
            moving = YES;
        } else {
            strip.sprite = nil;
        }
        strip.hidden = !icon || icon.hidden || (icon.alpha < .01 && !strip.sprite);
        strip.mirror.alpha = MDVisibility(dy, strip.bounds.size.height);
        strip.marker.alpha = icon.alpha;
        strip.mirror.transform = MDMirrorPose(pose,dx,dy);
    }
    if (!moving) [self stopMotion];
}
- (void)restore {
    [self stopMotion];
    UIView *dock = self.superview;
    UIView *stock = self.stock;
    if (stock) {
        if (self.stockContainsIcons) {
            stock.backgroundColor = self.savedBackgroundColor;
            if ([dock respondsToSelector:@selector(_applyGlass)]) {
                restoringGlass = YES;
                [dock _applyGlass];
                restoringGlass = NO;
            } else if (self.savedBackground && [stock respondsToSelector:@selector(_setBackground:)]) {
                [stock _setBackground:self.savedBackground];
            }
        } else {
            stock.hidden = self.wasHidden;
        }
    }
    self.stock = nil;
    self.stockContainsIcons = NO;
    self.savedBackground = nil;
    self.savedBackgroundColor = nil;
    for (UIView *icon in self.icons) [icon.layer removeAnimationForKey:animationKey];
    for (UIView *icon in self.icons) [owners removeObjectForKey:icon];
    self.icons = nil;
    for (UIView *strip in self.subviews) [strip removeFromSuperview];
    [self removeFromSuperview];
}
@end

static void collectIcons(UIView *parent, NSMutableArray *icons, Class iconClass) {
    for (UIView *child in parent.subviews) {
        if (child.hidden || [child isKindOfClass:MDShelf.class]) continue;
        if ([child isKindOfClass:iconClass]) {
            [icons addObject:child];
        } else {
            collectIcons(child, icons, iconClass);
        }
    }
}

static CGRect imageRect(UIView *icon, UIView *dock) {
    UIView *image = [icon respondsToSelector:@selector(_iconImageView)] ? [icon _iconImageView] : nil;
    UIView *source = [image isKindOfClass:UIView.class] && [image isDescendantOfView:icon] ? image : icon;
    return [source convertRect:source.bounds toView:dock];
}

// Graviboard 0.1.1 adds a snapshot to its stage immediately before hiding
// the corresponding icon. Match the untransformed center, even mid-flight.
static UIView *gravitySprite(UIView *icon) {
    Class stageClass = NSClassFromString(@"GBPhysicsStageView");
    if (!stageClass || !icon.window) return nil;
    for (UIView *parent = icon.superview; parent; parent = parent.superview) {
        for (UIView *stage in parent.subviews.reverseObjectEnumerator) {
            if (![stage isKindOfClass:stageClass]) continue;
            CGRect image = imageRect(icon,stage);
            CGRect full = [icon convertRect:icon.bounds toView:stage];
            for (UIView *sprite in stage.subviews.reverseObjectEnumerator) {
                CGPoint p = sprite.layer.position;
                if (hypot(p.x-CGRectGetMidX(image),p.y-CGRectGetMidY(image)) < 2 ||
                    hypot(p.x-CGRectGetMidX(full),p.y-CGRectGetMidY(full)) < 2) return sprite;
            }
        }
    }
    return nil;
}

static void syncReflection(MDReflection *strip) {
    UIView *icon = strip.source;
    strip.sprite = icon.alpha < .01 ? gravitySprite(icon) : nil;
    if (strip.sprite) [icon.layer removeAnimationForKey:animationKey];
    MDShelf *shelf = (MDShelf *)strip.superview;
    if (strip.mirror && (strip.sprite || [icon.layer animationForKey:animationKey])) [shelf trackMotion];
    strip.marker.alpha = icon.alpha;
    strip.hidden = icon.hidden || (icon.alpha < .01 && !strip.sprite);
}

static void addPageReflection(UIView *icon, UIView *sprite, MDShelf *shelf);

void MDAlphaChanged(UIView *icon) {
    MDShelf *shelf = (MDShelf *)[owners objectForKey:icon];
    if (!shelf) {
        if (icon.alpha >= .01) {
            [pageSprites removeObjectForKey:icon];
            return;
        }
        if (!enabled || !icon.window || [pageSprites objectForKey:icon]) return;
        UIView *sprite = gravitySprite(icon);
        if (!sprite) return;
        [pageSprites setObject:sprite forKey:icon];
        for (UIView *dock in docks.allObjects) {
            addPageReflection(icon,sprite,objc_getAssociatedObject(dock,&shelfKey));
        }
        return;
    }
    if (icon.alpha < .01) [icon.layer removeAnimationForKey:animationKey];
    for (MDReflection *strip in shelf.subviews) {
        if (strip.source == icon) syncReflection(strip);
    }
}

static NSString *dockTitle(UIView *icon) {
    // A second label would overlap SpringBoard's own text on custom layouts.
    // SpringBoard can report a nonzero label alpha without a Dock label.
    UIView *native = [icon respondsToSelector:@selector(labelView)] ? [icon labelView] : nil;
    if ([native isKindOfClass:UIView.class] && native.window && !native.hidden &&
        native.alpha > .01 && !CGRectIsEmpty(native.bounds) && [native isDescendantOfView:icon]) {
        CGRect frame = [native convertRect:native.bounds toView:icon];
        if (CGRectGetMidY(frame) >= CGRectGetMaxY(imageRect(icon,icon))) return nil;
    }
    id model = [icon respondsToSelector:@selector(icon)] ? [icon icon] : nil;
    NSString *location = [icon respondsToSelector:@selector(location)] ? [icon location] : nil;
    NSString *name = nil;
    if ([location isKindOfClass:NSString.class] && location.length &&
        [model respondsToSelector:@selector(displayNameForLocation:)]) {
        name = [model displayNameForLocation:location];
    }
    if (![name isKindOfClass:NSString.class] || !name.length) {
        name = [model respondsToSelector:@selector(displayName)] ? [model displayName] : nil;
    }
    if (![name isKindOfClass:NSString.class]) return nil;
    return [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static UILabel *classicLabel(UIView *icon, MDShelf *shelf, CGRect rect, CGFloat depth) {
    if (depth < 15) return nil;
    NSString *name = dockTitle(icon);
    if (!name.length) return nil;
    // Use the closest midpoint on either side, independent of icon order or RTL.
    CGFloat x = CGRectGetMidX(rect);
    CGFloat half = MIN(x, CGRectGetWidth(shelf.bounds)-x) - 6;
    for (UIView *other in shelf.icons) {
        if (other == icon) continue;
        CGFloat distance = fabs(CGRectGetMidX(imageRect(other,shelf))-x);
        half = MIN(half, distance*.5 - 3);
    }
    half = floor(MIN(half, rect.size.width*.85));
    if (half < 14) return nil;
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(x-half,0,half*2,depth)];
    label.text = name;
    label.textAlignment = NSTextAlignmentCenter;
    UIFont *font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:12];
    label.font = font ?: [UIFont boldSystemFontOfSize:12];
    label.numberOfLines = 1;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 10.0/12.0;
    label.baselineAdjustment = UIBaselineAdjustmentAlignCenters;
    label.textColor = UIColor.whiteColor;
    label.backgroundColor = UIColor.clearColor;
    label.shadowColor = UIColor.blackColor;
    label.shadowOffset = CGSizeMake(0,1);
    return label;
}

static void reflectIcon(UIView *icon, MDShelf *shelf, CGRect rect, UIView *pageSprite) {
    CGFloat available = CGRectGetHeight(shelf.bounds) - CGRectGetMaxY(rect);
    CGFloat depth = available - (classic ? 2 : 3);
    if (depth < 2) return;
    MDReflection *strip = [[MDReflection alloc] initWithFrame:CGRectMake(0, CGRectGetMaxY(rect), shelf.bounds.size.width, available)];
    strip.source = icon;
    strip.fromPage = pageSprite != nil;
    if (reflections) {
        UIImage *image = [icon respondsToSelector:@selector(iconImageSnapshot)] ? [icon iconImageSnapshot] : nil;
        if (![image isKindOfClass:UIImage.class] && [icon respondsToSelector:@selector(_iconImageView)]) {
            UIView *content = [icon _iconImageView];
            if ([content isKindOfClass:UIView.class] && !CGRectIsEmpty(content.bounds)) {
                UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithBounds:content.bounds];
                image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
                    [content.layer renderInContext:context.CGContext];
                }];
            }
        }
        if ([image isKindOfClass:UIImage.class]) {
            UIView *glass = [[UIView alloc] initWithFrame:CGRectMake(0,0,strip.bounds.size.width,depth)];
            UIImageView *mirror = [[UIImageView alloc] initWithImage:image];
            mirror.frame = (CGRect){{rect.origin.x,0},rect.size};
            strip.mirror = mirror;
            mirror.transform = CGAffineTransformMakeScale(1,-1);
            [glass addSubview:mirror];
            CAGradientLayer *fade = [CAGradientLayer layer];
            fade.frame = glass.bounds;
            fade.colors = @[(id)[UIColor colorWithWhite:0 alpha:classic ? .24 : .32].CGColor,
                            (id)UIColor.clearColor.CGColor];
            glass.layer.mask = fade;
            glass.clipsToBounds = YES;
            [strip addSubview:glass];
        }
    }
    if (pageSprite) {
        if (!strip.mirror) return;
        strip.sprite = pageSprite;
        // Graviboard changes the affine transform, leaving the sprite center
        // in stage coordinates. Map that rest position into the shelf once.
        CGPoint rest = [pageSprite.superview convertPoint:pageSprite.layer.position toView:shelf];
        strip.baseOffset = rest.y + rect.size.height*.5 - CGRectGetMaxY(rect);
        strip.hidden = YES;
        [shelf insertSubview:strip atIndex:0];
        [shelf trackMotion];
        return;
    }
    CGFloat x = CGRectGetMidX(rect);
    if (classic) {
        if (showLabels) strip.marker = classicLabel(icon,shelf,rect,depth);
    } else {
        UIView *bar = [[UIView alloc] initWithFrame:CGRectMake(x-5,depth,10,3)];
        bar.backgroundColor = UIColor.whiteColor;
        bar.layer.shadowColor = [UIColor colorWithRed:.65 green:.87 blue:1 alpha:1].CGColor;
        bar.layer.shadowOpacity = 1;
        bar.layer.shadowRadius = 4;
        bar.layer.shadowOffset = CGSizeZero;
        strip.marker = bar;
        [strip refreshLight];
    }
    if (strip.marker) [strip addSubview:strip.marker];
    [shelf addSubview:strip];
    syncReflection(strip);
}

static void addPageReflection(UIView *icon, UIView *sprite, MDShelf *shelf) {
    if (!reflections || !shelf.window || sprite.window != shelf.window ||
        !shelf.icons.count || [shelf.icons containsObject:icon]) return;
    // Widgets use a different snapshot geometry and have no app icon image.
    if (icon.bounds.size.width > 115 || icon.bounds.size.height > 130) return;
    CGFloat baseline = CGRectGetMaxY(imageRect(shelf.icons.firstObject,shelf));
    CGSize size = imageRect(icon,shelf).size;
    if (size.width <= 0 || size.height <= 0) return;
    CGPoint rest = [sprite.superview convertPoint:sprite.layer.position toView:shelf];
    CGRect rect = CGRectMake(rest.x-size.width*.5,baseline-size.height,size.width,size.height);
    reflectIcon(icon,shelf,rect,sprite);
}

static void hideStockBackground(MDShelf *shelf) {
    UIView *stock = shelf.stock;
    if (!stock) return;
    if (shelf.stockContainsIcons) {
        if ([stock respondsToSelector:@selector(_background)]) {
            id current = [stock _background];
            if (current) shelf.savedBackground = current;
        }
        if ([stock respondsToSelector:@selector(_setBackground:)]) {
            [stock _setBackground:nil];
        }
        stock.backgroundColor = nil;
    } else {
        stock.hidden = YES;
    }
}

static void render(UIView *dock) {
    MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
    UIView *stock = [dock respondsToSelector:@selector(backgroundView)] ? [dock backgroundView] : nil;
    if (!enabled || !dock.window || ![stock isKindOfClass:UIView.class] ||
        stock.superview != dock || !NSClassFromString(@"SBIconView")) {
        [shelf restore];
        return;
    }
    NSMutableArray<UIView *> *icons = [NSMutableArray array];
    collectIcons(dock,icons,NSClassFromString(@"SBIconView"));
    CGRect row = CGRectNull;
    BOOL containsIcons = NO;
    for (UIView *icon in icons) {
        row = CGRectUnion(row,imageRect(icon,dock));
        if (!containsIcons && [icon isDescendantOfView:stock]) containsIcons = YES;
    }
    CGRect bounds = dock.bounds;
    if (CGRectIsEmpty(row) || !CGRectIntersectsRect(row,bounds) ||
        row.size.height > bounds.size.height || bounds.size.width < bounds.size.height) {
        [shelf restore];
        return;
    }
    CGFloat top = CGRectGetMaxY(row) - row.size.height * (classic ? .41 : .49);
    CGFloat height = MIN(CGRectGetMaxY(bounds)-top, row.size.height*(classic ? .76 : .83));
    if (height < CGRectGetMaxY(row)-top+6) {
        [shelf restore];
        return;
    }
    if (!shelf) {
        shelf = [[MDShelf alloc] init];
        shelf.opaque = NO;
        shelf.backgroundColor = UIColor.clearColor;
        shelf.userInteractionEnabled = NO;
        shelf.accessibilityElementsHidden = YES;
        shelf.contentMode = UIViewContentModeRedraw;
        objc_setAssociatedObject(dock,&shelfKey,shelf,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (shelf.stock != stock || shelf.stockContainsIcons != containsIcons || shelf.superview != dock) {
        [shelf restore];
        shelf.stock = stock;
        shelf.stockContainsIcons = containsIcons;
        if (containsIcons) {
            shelf.savedBackgroundColor = stock.backgroundColor;
            if ([stock respondsToSelector:@selector(_background)]) {
                shelf.savedBackground = [stock _background];
            }
            [dock insertSubview:shelf belowSubview:stock];
        } else {
            shelf.wasHidden = stock.hidden;
            [dock insertSubview:shelf aboveSubview:stock];
        }
    }
    hideStockBackground(shelf);
    for (UIView *old in shelf.icons) {
        if (![icons containsObject:old] && [owners objectForKey:old] == shelf) {
            [owners removeObjectForKey:old];
            [old.layer removeAnimationForKey:animationKey];
        }
    }
    shelf.icons = icons;
    for (UIView *icon in icons) [owners setObject:shelf forKey:icon];
    if (!bounce) for (UIView *icon in icons) [icon.layer removeAnimationForKey:animationKey];
    CGFloat margin = classic ? 0 : MAX(0, MIN(8, (bounds.size.width-row.size.width)/2 - 12));
    shelf.frame = CGRectMake(bounds.origin.x+margin,top,bounds.size.width-2*margin,height);
    [shelf setNeedsDisplay];
    for (UIView *child in shelf.subviews) [child removeFromSuperview];
    for (UIView *icon in icons) reflectIcon(icon,shelf,imageRect(icon,shelf),nil);
    for (UIView *icon in pageSprites.keyEnumerator) {
        addPageReflection(icon,[pageSprites objectForKey:icon],shelf);
    }
}

void MDDockGlassApplied(UIView *dock) {
    if (restoringGlass || !enabled || !dock) return;
    MDShelf *shelf = objc_getAssociatedObject(dock, &shelfKey);
    if (shelf && shelf.superview == dock && shelf.stock && shelf.stockContainsIcons) {
        hideStockBackground(shelf);
    }
}

void MDLayout(UIView *dock) {
    if (!dock || objc_getAssociatedObject(dock,&pendingKey)) return;
    [docks addObject:dock];
    objc_setAssociatedObject(dock,&pendingKey,@YES,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView *weakDock = dock;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *view = weakDock;
        if (!view) return;
        [UIView performWithoutAnimation:^{ render(view); }];
        objc_setAssociatedObject(view,&pendingKey,nil,OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    });
}

#define MDDomain CFSTR("dev.benjweaver.mavericksdock.preferences")
static BOOL setting(CFStringRef key, BOOL fallback) {
    Boolean valid = false;
    Boolean value = CFPreferencesGetAppBooleanValue(key,MDDomain,&valid);
    return valid ? value : fallback;
}

void MDRefresh(void) {
    if (!pageSprites) pageSprites = [NSMapTable weakToWeakObjectsMapTable];
    if (!owners) owners = [NSMapTable weakToWeakObjectsMapTable];
    if (!docks) docks = [NSHashTable weakObjectsHashTable];
    CFPreferencesAppSynchronize(MDDomain);
    enabled = setting(CFSTR("Enabled"),YES);
    classic = setting(CFSTR("Classic"),NO);
    showLabels = setting(CFSTR("ShowLabels"),YES);
    reflections = setting(CFSTR("Reflections"),YES);
    bounce = setting(CFSTR("Bounce"),YES);
    for (UIView *dock in docks.allObjects) MDLayout(dock);
}

void MDBanner(NSString *identifier) {
    if (!enabled || !bounce || UIAccessibilityIsReduceMotionEnabled()) return;
    for (UIView *dock in docks.allObjects) {
        if (!dock.window || !CGRectIntersectsRect([dock convertRect:dock.bounds toView:dock.window],dock.window.bounds)) continue;
        MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
        for (UIView *icon in shelf.icons) {
            if (![icon isDescendantOfView:dock] || ![icon respondsToSelector:@selector(icon)]) continue;
            id model = [icon icon];
            if (![model respondsToSelector:@selector(applicationBundleID)] ||
                ![identifier isEqual:[model applicationBundleID]]) continue;
            BOOL visible = YES;
            for (UIView *v = icon; v; v = v.superview) {
                if (v.hidden || v.alpha < .01) { visible = NO; break; }
            }
            if (!visible || ([icon respondsToSelector:@selector(isEditing)] && [icon isEditing]) ||
                ([icon respondsToSelector:@selector(isDragging)] && [icon isDragging]) ||
                ([icon respondsToSelector:@selector(isShowingContextMenu)] && [icon isShowingContextMenu]) ||
                [icon.layer animationForKey:animationKey]) continue;
            CGFloat rise = MIN(36, icon.bounds.size.height*.54);
            CAKeyframeAnimation *jump = [CAKeyframeAnimation animationWithKeyPath:@"position.y"];
            jump.additive = YES;
            jump.values = @[@0,@(-rise),@0,@(-rise*.44),@0,@(-rise*.15),@0];
            jump.keyTimes = @[@0,@.23,@.46,@.62,@.78,@.89,@1];
            CAMediaTimingFunction *up = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseOut];
            CAMediaTimingFunction *down = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionEaseIn];
            jump.timingFunctions = @[up,down,up,down,up,down];
            jump.duration = .94;
            [icon.layer addAnimation:jump forKey:animationKey];
            if (shelf.subviews.count) [shelf trackMotion];
        }
    }
}


void MDRefreshLights(void) {
    if (classic || !enabled) return;
    for (UIView *dock in docks.allObjects) {
        MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
        for (MDReflection *strip in shelf.subviews) [strip refreshLight];
    }
}
