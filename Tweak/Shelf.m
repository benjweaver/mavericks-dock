#import "Shelf.h"
#import "Glass.h"
#import "Mirror.h"
#import <objc/runtime.h>

@interface NSObject (MDSpringBoard)
+ (id)sharedInstance;
- (UIView *)backgroundView;
- (UIView *)mainPlatterView;
- (UIView *)shadowView;
- (UIView *)accessoryIconView;
- (BOOL)isAccessoryIconViewVisible;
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
- (UIFont *)labelFont;
- (NSString *)applicationBundleID;
- (BOOL)isEditing;
- (BOOL)isDragging;
- (BOOL)isShowingContextMenu;
- (id)iconManager;
- (id)iconImageAppearance;
- (BOOL)isDark;
- (BOOL)hasGlass;
- (UIColor *)tintColor;
- (NSUInteger)dockEdge;
- (UIView *)dockListView;
- (UIView *)userIconListView;
- (id)homeScreenController;
@end

static NSHashTable<UIView *> *docks;
static NSMapTable<UIView *, UIView *> *owners;
// Only source views seen entering a Graviboard stage are tracked. Neither
// the stage nor the source icons should be kept alive by this lookup.
static NSMapTable<UIView *, UIView *> *pageSprites;
static BOOL enabled, classic, dark, darkModeOnly, darkIconsOnly, glassy, glassIconsOnly, showLabels, mavericksLabels, classicFont, reflections, lights, bounce, restoringGlass;
static char shelfKey, pendingKey;
static NSString *const animationKey = @"dev.benjweaver.mavericksdock.bounce";

@interface MDReflection : UIView
@property(nonatomic, weak) UIView *source;
@property(nonatomic, weak) UIView *sprite;
@property(nonatomic) UIImageView *mirror;
@property(nonatomic) BOOL fromPage;
@property(nonatomic) CGFloat baseOffset;
@property(nonatomic) UILabel *label;
@property(nonatomic) UIView *light;
- (void)refreshLight;
@end

@implementation MDReflection
- (void)refreshLight {
    if (!self.light) return;
    id model = [self.source respondsToSelector:@selector(icon)] ? [self.source icon] : nil;
    id app = [model respondsToSelector:@selector(application)] ? [model application] : nil;
    id state = [app respondsToSelector:@selector(processState)] ? [app processState] : nil;
    self.light.hidden = ![state respondsToSelector:@selector(isRunning)] || ![state isRunning];
}
@end

@interface MDShelf : UIView
@property(nonatomic, weak) UIView *stock;
@property(nonatomic, weak) UIView *shadow;
@property(nonatomic) BOOL shadowWasHidden;
@property(nonatomic) CADisplayLink *motion;
- (void)trackMotion;
- (void)updateMotion:(CADisplayLink *)sender;
@property(nonatomic) BOOL wasHidden;
@property(nonatomic) BOOL stockContainsIcons;
@property(nonatomic) id savedBackground;
@property(nonatomic) UIColor *savedBackgroundColor;
@property(nonatomic, copy) NSArray<UIView *> *icons;
@property(nonatomic) MDStyle style;
@property(nonatomic) UIColor *glassTint;
// A panel instead of a shelf, for a Dock at the side of the screen or one without
// room below its icons.
@property(nonatomic) BOOL flat;
@property(nonatomic) BOOL side;
@property(nonatomic) BOOL onLeft;
@property(nonatomic) CGFloat base;
- (void)updateStyle;
@end

// What the Home Screen's icons look like now: light, dark, clear, or tinted.
// Nil before iOS 18, where icons have one look. A foldable iPhone has a Home
// Screen of its own on each display.
static id iconAppearance(UIView *view) {
    UIScene *scene = view.window.windowScene;
    id home = [scene respondsToSelector:@selector(homeScreenController)] ? [(id)scene homeScreenController] : nil;
    if ([home respondsToSelector:@selector(iconManager)]) {
        id own = [home iconManager];
        if ([own respondsToSelector:@selector(iconImageAppearance)]) return [own iconImageAppearance];
    }
    Class controllerClass = NSClassFromString(@"SBIconController");
    id controller = [controllerClass respondsToSelector:@selector(sharedInstance)] ? [controllerClass sharedInstance] : nil;
    id manager = [controller respondsToSelector:@selector(iconManager)] ? [controller iconManager] : nil;
    return [manager respondsToSelector:@selector(iconImageAppearance)] ? [manager iconImageAppearance] : nil;
}

static MDStyle shelfStyle(UIView *shelf) {
    if (classic) return MDStyleClassic;
    id icons = iconAppearance(shelf);
    if (glassy && (!glassIconsOnly || ([icons respondsToSelector:@selector(hasGlass)] && [icons hasGlass]))) return MDStyleGlassy;
    BOOL night = shelf.traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
    if (darkIconsOnly && [icons respondsToSelector:@selector(isDark)]) night = [icons isDark];
    return dark && (night || !(darkModeOnly || darkIconsOnly)) ? MDStyleDarkMavericks : MDStyleMavericks;
}

// A glassy shelf takes the color of tinted icons.
static UIColor *shelfTint(UIView *shelf, MDStyle style) {
    if (style != MDStyleGlassy) return nil;
    id icons = iconAppearance(shelf);
    if (![icons respondsToSelector:@selector(hasGlass)] || ![icons hasGlass] ||
        ![icons respondsToSelector:@selector(tintColor)]) return nil;
    UIColor *tint = [icons tintColor];
    return [tint isKindOfClass:UIColor.class] ? tint : nil;
}

// White with a shadow on dark glass, plain black on the pale one.
static void colorLabel(UILabel *label, MDStyle style) {
    BOOL pale = style == MDStyleMavericks;
    label.textColor = pale ? UIColor.blackColor : UIColor.whiteColor;
    label.shadowColor = pale ? nil : UIColor.blackColor;
}

@implementation MDShelf
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    // UIKit doesn't report SpringBoard's own trait to traitCollectionDidChange:.
    Class iconStyle = NSClassFromString(@"SBSUITraitHomeScreenIconStyle");
    if (@available(iOS 17.0, *)) {
        if (self && iconStyle) [self registerForTraitChanges:@[iconStyle] withAction:@selector(iconStyleDidChange)];
    }
    return self;
}
- (void)drawRect:(CGRect)rect {
    (void)rect;
    CGContextRef context = UIGraphicsGetCurrentContext();
    if (self.flat && self.onLeft) {
        CGContextTranslateCTM(context, self.bounds.size.width, 0);
        CGContextScaleCTM(context, -1, 1);
    }
    if (self.flat) MDPanel(context, self.bounds, self.style);
    else MDGlass(context, self.bounds, self.style);
    CGFloat red, green, blue;
    if ([self.glassTint getRed:&red green:&green blue:&blue alpha:NULL]) {
        if (self.flat) MDPanelTint(context, self.bounds, red, green, blue);
        else MDGlassTint(context, self.bounds, red, green, blue);
    }
}
- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self updateStyle];
    // The icons can follow the system too, but a moment later than this view.
    [self iconStyleDidChange];
}
- (void)iconStyleDidChange {
    __weak MDShelf *shelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{ [shelf updateStyle]; });
    // The reflections are pictures of the icons, which fade to their new look and
    // can still be loading it. So take new ones when that should be over, twice.
    for (NSNumber *delay in @[@.6,@2]) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)),
            dispatch_get_main_queue(), ^{ MDLayout(shelf.superview); });
    }
}
- (void)updateStyle {
    MDStyle style = shelfStyle(self);
    UIColor *tint = shelfTint(self,style);
    if (style == self.style && (tint == self.glassTint || [tint isEqual:self.glassTint])) return;
    self.style = style;
    self.glassTint = tint;
    [self setNeedsDisplay];
    for (MDReflection *strip in self.subviews) colorLabel(strip.label, style);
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
        strip.label.alpha = strip.light.alpha = icon.alpha;
        strip.mirror.transform = MDMirrorPose(pose,dx,dy);
    }
    if (!moving) [self stopMotion];
}
- (void)updatePlatterShadow:(UIView *)platter {
    // SpringBoard can replace the shadow image view without replacing the platter.
    UIView *shadow = [platter respondsToSelector:@selector(shadowView)] ? [platter shadowView] : nil;
    if (![shadow isKindOfClass:UIImageView.class] || shadow.superview != platter || shadow == self.stock) shadow = nil;
    if (self.shadow != shadow) {
        self.shadow.hidden = self.shadowWasHidden;
        self.shadow = shadow;
        self.shadowWasHidden = shadow.hidden;
    }
    if (shadow && !shadow.hidden) shadow.hidden = YES;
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
    [self updatePlatterShadow:nil];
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
    strip.label.alpha = strip.light.alpha = icon.alpha;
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

UIFont *MDLabelFont(UIFont *stock) {
    if (!classicFont || ![stock isKindOfClass:UIFont.class]) return stock;
    return [UIFont fontWithName:@"HelveticaNeue-Bold" size:stock.pointSize] ?: stock;
}

// SpringBoard centers a label's shadow as if the font had even margins above and
// below. Helvetica Neue's are not, which put the shadow 3 points too high.
UIEdgeInsets MDLabelInsets(UIFont *font, UIEdgeInsets stock) {
    if (!classicFont || ![font isKindOfClass:UIFont.class] ||
        ![font.fontName isEqualToString:@"HelveticaNeue-Bold"]) return stock;
    stock.top = stock.bottom = MIN(stock.top,stock.bottom);
    return stock;
}

// The font of all other icons, whichever that is, so the Dock matches them.
static UIFont *dockLabelFont(UIView *icon) {
    UIFont *font = [icon respondsToSelector:@selector(labelFont)] ? [icon labelFont] : nil;
    return [font isKindOfClass:UIFont.class] ? font : [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
}

static UILabel *newLabel(UIView *icon, MDShelf *shelf, CGRect rect, CGFloat depth) {
    if (depth < 15) return nil;
    NSString *name = dockTitle(icon);
    if (!name.length) return nil;
    // Use the closest midpoint on either side, independent of icon order or RTL.
    CGFloat x = CGRectGetMidX(rect);
    CGFloat half = MIN(x, CGRectGetWidth(shelf.bounds)-x) - 6;
    for (UIView *other in shelf.icons) {
        CGRect place = imageRect(other,shelf);
        if (other == icon || CGRectGetMaxY(place) <= CGRectGetMinY(rect)) continue;   // in a row above
        CGFloat distance = fabs(CGRectGetMidX(place)-x);
        half = MIN(half, distance*.5 - 3);
    }
    half = floor(MIN(half, rect.size.width*.85));
    if (half < 14) return nil;
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(x-half,0,half*2,depth)];
    label.text = name;
    label.textAlignment = NSTextAlignmentCenter;
    label.font = dockLabelFont(icon);
    label.numberOfLines = 1;
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = MIN(1, 10.0/label.font.pointSize);
    label.baselineAdjustment = UIBaselineAdjustmentAlignCenters;
    label.backgroundColor = UIColor.clearColor;
    label.shadowOffset = CGSizeMake(0,1);
    colorLabel(label,shelf.style);
    return label;
}

// Clear and tinted icons are live glass. Their own snapshot holds the glass's raw
// data, in the wrong colors, so this one comes from the screen.
static UIImage *glassSnapshot(UIView *icon) {
    id look = iconAppearance(icon);
    if (![look respondsToSelector:@selector(hasGlass)] || ![look hasGlass]) return nil;
    UIView *source = [icon respondsToSelector:@selector(_iconImageView)] ? [icon _iconImageView] : nil;
    if (![source isKindOfClass:UIView.class] || !source.window || CGRectIsEmpty(source.bounds)) return nil;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithBounds:source.bounds];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        (void)context;
        [source drawViewHierarchyInRect:source.bounds afterScreenUpdates:NO];
    }];
}

static void addLight(MDReflection *strip, CGRect frame) {
    UIView *bar = [[UIView alloc] initWithFrame:frame];
    bar.backgroundColor = UIColor.whiteColor;
    bar.layer.shadowColor = [UIColor colorWithRed:.65 green:.87 blue:1 alpha:1].CGColor;
    bar.layer.shadowOpacity = 1;
    bar.layer.shadowRadius = 4;
    bar.layer.shadowOffset = CGSizeZero;
    strip.light = bar;
    [strip addSubview:bar];
    [strip refreshLight];
}

// An icon on a panel, or above another row of icons, only has a light: at the
// outer edge of a Dock at the side, and otherwise just below the icon.
static void lightIcon(UIView *icon, MDShelf *shelf, CGRect rect) {
    if (!lights) return;
    CGFloat x = CGRectGetMidX(rect), y = CGRectGetMaxY(rect)+4;
    if (shelf.side) {
        CGFloat width = shelf.bounds.size.width;
        y = CGRectGetMidY(rect);
        if (shelf.onLeft) x = CGRectGetMinX(rect) < rect.size.width ? 3 : CGRectGetMinX(rect)-4;
        else x = width-CGRectGetMinX(rect) < rect.size.width*2 ? width-3 : CGRectGetMaxX(rect)+4;
    }
    CGSize size = shelf.side ? CGSizeMake(3,10) : CGSizeMake(10,3);
    MDReflection *strip = [[MDReflection alloc] initWithFrame:
        CGRectMake(x-size.width/2,y-size.height/2,size.width,size.height)];
    strip.source = icon;
    addLight(strip,strip.bounds);
    [shelf addSubview:strip];
    syncReflection(strip);
}

static void reflectIcon(UIView *icon, MDShelf *shelf, CGRect rect, UIView *pageSprite) {
    if (shelf.flat || CGRectGetMidY(rect)+rect.size.height <= shelf.base) {
        lightIcon(icon,shelf,rect);
        return;
    }
    CGFloat available = CGRectGetHeight(shelf.bounds) - CGRectGetMaxY(rect);
    CGFloat depth = available - (classic ? 2 : 3);
    if (depth < 2) return;
    MDReflection *strip = [[MDReflection alloc] initWithFrame:CGRectMake(0, CGRectGetMaxY(rect), shelf.bounds.size.width, available)];
    strip.source = icon;
    strip.fromPage = pageSprite != nil;
    if (reflections) {
        UIImage *image = glassSnapshot(icon);
        if (!image && [icon respondsToSelector:@selector(iconImageSnapshot)]) image = [icon iconImageSnapshot];
        if (![image isKindOfClass:UIImage.class]) {
            UIView *content = [icon respondsToSelector:@selector(_iconImageView)] ? [icon _iconImageView] : nil;
            // The App Library tile is a stack of small icons without a single image view.
            UIView *dock = shelf.superview;
            if (!content && [dock respondsToSelector:@selector(accessoryIconView)] &&
                icon == [dock accessoryIconView]) content = icon;
            if ([content isKindOfClass:UIView.class] && !CGRectIsEmpty(content.bounds)) {
                UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithBounds:content.bounds];
                image = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
                    [content.layer renderInContext:context.CGContext];
                }];
            }
        }
        if ([image isKindOfClass:UIImage.class]) {
            UIImageView *mirror = [[UIImageView alloc] initWithImage:image];
            UIView *glass = [[UIView alloc] initWithFrame:CGRectMake(0,0,strip.bounds.size.width,depth)];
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
    if (classic ? showLabels : mavericksLabels) {
        strip.label = newLabel(icon,shelf,rect,depth);
        if (strip.label) [strip addSubview:strip.label];
    }
    if (lights) addLight(strip,CGRectMake(x-5,available-3,10,3));
    [shelf addSubview:strip];
    syncReflection(strip);
}

static void addPageReflection(UIView *icon, UIView *sprite, MDShelf *shelf) {
    if (!reflections || shelf.flat || !shelf.window || sprite.window != shelf.window ||
        !shelf.icons.count || [shelf.icons containsObject:icon]) return;
    // Widgets use a different snapshot geometry and have no app icon image.
    if (icon.bounds.size.width > 115 || icon.bounds.size.height > 130) return;
    CGFloat baseline = shelf.base;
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
        id current = [stock respondsToSelector:@selector(_background)] ? [stock _background] : nil;
        if (current && [stock respondsToSelector:@selector(_setBackground:)]) {
            shelf.savedBackground = current;
            [stock _setBackground:nil];
        }
        if (stock.backgroundColor) stock.backgroundColor = nil;
    } else if (!stock.hidden) {
        stock.hidden = YES;
    }
}

static void render(UIView *dock) {
    MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
    Class iconClass = NSClassFromString(@"SBIconView");
    if (!enabled || !dock.window || !iconClass) {
        [shelf restore];
        return;
    }
    // The floating Dock can span the screen. Its platter owns the visible
    // bounds and shadow. Older versions expose a material inside that platter.
    // On Liquid Glass the platter itself carries the effect and the icon lists.
    BOOL floating = [dock respondsToSelector:@selector(mainPlatterView)];
    UIView *platter = floating ? [dock mainPlatterView] : nil;
    UIView *stock = [dock respondsToSelector:@selector(backgroundView)] ? [dock backgroundView] : nil;
    if (!stock && [platter respondsToSelector:@selector(backgroundView)]) stock = [platter backgroundView];
    if (!stock) stock = platter;
    UIView *anchor = floating ? platter : stock;
    if (![anchor isKindOfClass:UIView.class] || anchor.superview != dock ||
        ![stock isKindOfClass:UIView.class] || ![stock isDescendantOfView:anchor]) {
        [shelf restore];
        return;
    }
    NSMutableArray<UIView *> *icons = [NSMutableArray array];
    collectIcons(dock,icons,iconClass);
    if (floating && [dock respondsToSelector:@selector(isAccessoryIconViewVisible)] &&
        ![dock isAccessoryIconViewVisible] && [dock respondsToSelector:@selector(accessoryIconView)]) {
        UIView *accessory = [dock accessoryIconView];
        if (accessory) [icons removeObjectIdenticalTo:accessory];
    }
    CGRect row = CGRectNull;
    BOOL containsIcons = NO;
    for (UIView *icon in icons) {
        row = CGRectUnion(row,imageRect(icon,dock));
        if (!containsIcons && [icon isDescendantOfView:stock]) containsIcons = YES;
    }
    CGRect bounds = floating ? [platter convertRect:platter.bounds toView:dock] : dock.bounds;
    if (CGRectIsEmpty(row) || !CGRectIntersectsRect(row,bounds)) {
        [shelf restore];
        return;
    }
    // The Dock's own icons can have more than one row. The shelf is under the lowest.
    UIView *list = nil;
    if ([dock respondsToSelector:@selector(userIconListView)]) list = [dock userIconListView];
    else if ([dock respondsToSelector:@selector(dockListView)]) list = [dock dockListView];
    CGRect mates = CGRectNull;
    CGSize size = CGSizeZero;
    for (UIView *icon in icons) {
        if (list && ![icon isDescendantOfView:list]) continue;
        CGRect image = imageRect(icon,dock);
        if (CGRectIsNull(mates)) size = image.size;
        mates = CGRectUnion(mates,image);
    }
    if (CGRectIsNull(mates)) {
        mates = row;
        size = imageRect(icons.firstObject,dock).size;
    }
    NSUInteger edge = dock.bounds.size.height > dock.bounds.size.width ? UIRectEdgeRight : UIRectEdgeBottom;
    if ([dock respondsToSelector:@selector(dockEdge)]) edge = [dock dockEdge];
    BOOL side = edge == UIRectEdgeLeft || edge == UIRectEdgeRight;
    CGFloat base = CGRectGetMaxY(mates);
    CGFloat top = base - size.height * (classic ? .41 : .49);
    CGFloat height = MIN(CGRectGetMaxY(bounds)-top, size.height*(classic ? .76 : .83));
    BOOL flat = side || height < base-top+6;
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
        } else {
            shelf.wasHidden = stock.hidden;
        }
        if (floating || containsIcons) [dock insertSubview:shelf belowSubview:anchor];
        else [dock insertSubview:shelf aboveSubview:anchor];
    }
    [shelf updatePlatterShadow:platter];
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
    shelf.side = side;
    shelf.onLeft = edge == UIRectEdgeLeft;
    shelf.flat = flat;
    CGFloat margin = classic || floating ? 0 : MAX(0, MIN(8, (bounds.size.width-row.size.width)/2 - 12));
    if (!flat) shelf.frame = CGRectMake(bounds.origin.x+margin,top,bounds.size.width-2*margin,height);
    else shelf.frame = floating ? bounds : CGRectInset(mates,-12,-12);
    shelf.base = base - shelf.frame.origin.y;
    shelf.style = shelfStyle(shelf);
    shelf.glassTint = shelfTint(shelf,shelf.style);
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

void MDLayoutDocks(void) {
    for (UIView *dock in docks.allObjects) MDLayout(dock);
}

void MDRefresh(void) {
    if (!pageSprites) pageSprites = [NSMapTable weakToWeakObjectsMapTable];
    if (!owners) owners = [NSMapTable weakToWeakObjectsMapTable];
    if (!docks) docks = [NSHashTable weakObjectsHashTable];
    CFPreferencesAppSynchronize(MDDomain);
    enabled = setting(CFSTR("Enabled"),YES);
    classic = setting(CFSTR("Classic"),NO);
    dark = setting(CFSTR("DarkMavericks"),NO);
    darkModeOnly = setting(CFSTR("DarkModeOnly"),NO);
    darkIconsOnly = setting(CFSTR("DarkIconsOnly"),NO);
    glassy = setting(CFSTR("GlassyMavericks"),NO);
    glassIconsOnly = setting(CFSTR("GlassIconsOnly"),NO);
    showLabels = setting(CFSTR("ShowLabels"),YES);
    mavericksLabels = setting(CFSTR("MavericksLabels"),NO);
    BOOL hadFont = classicFont;
    classicFont = enabled && setting(CFSTR("ClassicFont"),NO);
    reflections = setting(CFSTR("Reflections"),YES);
    lights = classic ? setting(CFSTR("ClassicLights"),NO) : setting(CFSTR("MavericksLights"),YES);
    bounce = setting(CFSTR("Bounce"),YES);
    MDLayoutDocks();
    // Every icon draws its name again when the text size changes, on all pages.
    UIApplication *app = UIApplication.sharedApplication;
    if (app && classicFont != hadFont) {
        [NSNotificationCenter.defaultCenter postNotificationName:UIContentSizeCategoryDidChangeNotification object:app];
    }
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
            // Away from the edge of the screen: up, or to the inside from the side.
            CGFloat rise = MIN(36, icon.bounds.size.height*.54) * (shelf.side && shelf.onLeft ? -1 : 1);
            CAKeyframeAnimation *jump = [CAKeyframeAnimation animationWithKeyPath:
                shelf.side ? @"position.x" : @"position.y"];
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
