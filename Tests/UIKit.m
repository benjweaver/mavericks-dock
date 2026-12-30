// UIKit integration fixture. Compile only in a Simulator app. Include the
// implementation to exercise the exact renderer without SpringBoard or Logos.
#import "../Tweak/Shelf.m"
#include <assert.h>

@interface GBPhysicsStageView : UIView @end
@implementation GBPhysicsStageView @end

@interface SBIconView : UIView
@property(nonatomic) UIImageView *tile;
@property(nonatomic) NSString *name;
@property(nonatomic) NSString *localizedTitle;
@property(nonatomic) UIView *labelView;
@property(nonatomic) UIFont *labelFont;
@end
@implementation SBIconView
- (id)icon { return self; }
- (id)application { return self; }
- (id)processState { return self; }
- (BOOL)isRunning { return YES; }
- (NSString *)displayName { return self.name; }
- (NSString *)location { return @"Dock"; }
- (NSString *)displayNameForLocation:(NSString *)location {
    assert([location isEqualToString:@"Dock"]);
    return self.localizedTitle;
}
- (NSString *)applicationBundleID { return self.name; }
- (UIView *)_iconImageView { return self.tile; }
- (UIImage *)iconImageSnapshot { return self.tile.image; }
- (void)setAlpha:(CGFloat)alpha { [super setAlpha:alpha]; MDAlphaChanged(self); }
@end

// The look of the Home Screen's icons, as SpringBoard has it.
@interface SBIconController : NSObject
@property(nonatomic, getter=isDark) BOOL dark;
@property(nonatomic) BOOL hasGlass;
@property(nonatomic) UIColor *tintColor;
@end
@implementation SBIconController
+ (id)sharedInstance {
    static SBIconController *controller;
    if (!controller) controller = [SBIconController new];
    return controller;
}
- (id)iconManager { return self; }
- (id)iconImageAppearance { return self; }
@end

@interface DockFixture : UIView
@property(nonatomic) UIView *backgroundView;
@end
@implementation DockFixture @end

@interface GlassBackgroundFixture : UIView
@property(nonatomic) id mdGlassEffect;
- (id)_background;
- (void)_setBackground:(id)background;
@end
@implementation GlassBackgroundFixture
- (id)_background { return self.mdGlassEffect; }
- (void)_setBackground:(id)background { self.mdGlassEffect = background; }
@end

@interface GlassDockFixture : UIView
@property(nonatomic) GlassBackgroundFixture *backgroundView;
@property(nonatomic) NSInteger applyGlassCount;
- (void)_applyGlass;
@end
@implementation GlassDockFixture
- (void)_applyGlass {
    self.applyGlassCount++;
    [self.backgroundView _setBackground:@"LiquidGlass"];
    MDDockGlassApplied(self);
}
@end

@interface FloatingPlatterFixture : GlassBackgroundFixture
@property(nonatomic) UIImageView *shadowView;
@end
@implementation FloatingPlatterFixture @end

@interface SBFloatingDockView : UIView
@property(nonatomic) FloatingPlatterFixture *mainPlatterView;
@property(nonatomic) UIView *accessoryIconView;
@property(nonatomic, getter=isAccessoryIconViewVisible) BOOL accessoryIconViewVisible;
@end
@implementation SBFloatingDockView @end

@interface LegacyFloatingDockFixture : SBFloatingDockView
@property(nonatomic) UIView *backgroundView;
@end
@implementation LegacyFloatingDockFixture @end

@interface GlassFloatingDockFixture : SBFloatingDockView
@property(nonatomic) GlassBackgroundFixture *glassContainerView;
@end
@implementation GlassFloatingDockFixture @end

static FloatingPlatterFixture *addPlatter(SBFloatingDockView *dock, CGRect frame) {
    FloatingPlatterFixture *platter = [[FloatingPlatterFixture alloc] initWithFrame:frame];
    platter.shadowView = [[UIImageView alloc] initWithFrame:CGRectInset(platter.bounds,-20,-20)];
    [platter addSubview:platter.shadowView];
    dock.mainPlatterView = platter;
    [dock addSubview:platter];
    return platter;
}

static void addDockList(UIView *parent, CGFloat x, NSString *name) {
    UIView *list = [[UIView alloc] initWithFrame:CGRectMake(x,0,87.5,107)];
    [parent addSubview:list];
    SBIconView *icon = [[SBIconView alloc] initWithFrame:CGRectMake(19.5,19.5,68,68)];
    icon.name = name;
    icon.tile = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"star.fill"]];
    icon.tile.frame = icon.bounds;
    [icon addSubview:icon.tile];
    [list addSubview:icon];
}

static MDShelf *checkFloatingShelf(SBFloatingDockView *dock) {
    render(dock);
    MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
    assert(shelf.window && !shelf.userInteractionEnabled);
    CGRect frame = [shelf convertRect:shelf.bounds toView:dock];
    assert(frame.origin.x == dock.mainPlatterView.frame.origin.x);
    assert(frame.size.width == dock.mainPlatterView.frame.size.width);
    assert(CGRectGetMaxY(frame) == CGRectGetMaxY(dock.mainPlatterView.frame));
    return shelf;
}

static void testFloatingDock(UIView *root) {
    CGRect dockFrame = CGRectMake(0,300,834,115);
    // Before Liquid Glass, the background lives in a decorative platter.
    // The icon list remains a sibling even with just one pinned app.
    LegacyFloatingDockFixture *legacy = [[LegacyFloatingDockFixture alloc] initWithFrame:dockFrame];
    [root addSubview:legacy];
    FloatingPlatterFixture *old = addPlatter(legacy,CGRectMake(364,0,107,107));
    legacy.backgroundView = [[UIView alloc] initWithFrame:old.bounds];
    [old addSubview:legacy.backgroundView];
    addDockList(legacy,364,@"Mail");
    classic = NO;
    enabled = reflections = lights = showLabels = YES;
    MDShelf *shelf = checkFloatingShelf(legacy);
    assert(shelf.icons.count == 1);
    assert(old.hidden || (legacy.backgroundView.hidden && old.shadowView.hidden));
    enabled = NO;
    render(legacy);
    assert(!shelf.superview && !old.hidden && !legacy.backgroundView.hidden && !old.shadowView.hidden);
    [legacy removeFromSuperview];

    // On iPadOS 27 the platter owns the glass. Its inner group contains
    // pinned, recent, and utility lists. App Library supplies no snapshot.
    GlassFloatingDockFixture *dock = [[GlassFloatingDockFixture alloc] initWithFrame:dockFrame];
    [root addSubview:dock];
    UIView *touch = [[UIView alloc] initWithFrame:CGRectMake(232,0,369.5,107)];
    [dock addSubview:touch];
    FloatingPlatterFixture *platter = addPlatter(dock,touch.frame);
    [platter _setBackground:@"Glass"];
    GlassBackgroundFixture *group = [[GlassBackgroundFixture alloc] initWithFrame:platter.bounds];
    dock.glassContainerView = group;
    [group _setBackground:@"Group"];
    [platter insertSubview:group atIndex:0];
    UIView *divider = [[UIView alloc] initWithFrame:CGRectMake(97,18.5,1,70)];
    [group addSubview:divider];
    addDockList(group,0,@"Mail");
    addDockList(group,87.5,@"Music");
    addDockList(group,175,@"Files");
    SBIconView *library = [[SBIconView alloc] initWithFrame:CGRectMake(282,19.5,68,68)];
    library.backgroundColor = UIColor.systemBlueColor;
    dock.accessoryIconView = library;
    dock.accessoryIconViewVisible = YES;
    [group addSubview:library];
    enabled = YES;
    for (int style=0;style<2;style++) {
        classic = style;
        shelf = checkFloatingShelf(dock);
        assert(!platter.hidden && ![platter _background] && platter.shadowView.hidden);
        assert(!group.hidden && [[group _background] isEqual:@"Group"]);
        assert(!divider.hidden && !touch.hidden);
        assert([dock hitTest:[group convertPoint:library.center toView:dock] withEvent:nil] == library);
        assert(shelf.subviews.count == 4 && [shelf.icons containsObject:library]);
        for (MDReflection *strip in shelf.subviews) {
            assert(strip.mirror.image);
            if (strip.source != library) {
                assert((strip.label != nil) == classic && strip.light);
            }
        }
    }
    dock.accessoryIconViewVisible = NO;
    shelf = checkFloatingShelf(dock);
    assert(shelf.subviews.count == 3 && ![shelf.icons containsObject:library]);
    dock.accessoryIconViewVisible = YES;
    // Resizing can replace just the shadow and reapply the system material.
    UIImageView *oldShadow = platter.shadowView;
    [oldShadow removeFromSuperview];
    platter.shadowView = [UIImageView new];
    [platter addSubview:platter.shadowView];
    [platter _setBackground:@"NewAppearance"];
    platter.frame = CGRectMake(188,4,457,107);
    group.frame = platter.bounds;
    checkFloatingShelf(dock);
    assert(!oldShadow.hidden && platter.shadowView.hidden && ![platter _background]);
    [platter removeFromSuperview];
    FloatingPlatterFixture *replacement = addPlatter(dock,touch.frame);
    replacement.shadowView.hidden = YES;
    [replacement _setBackground:@"NewGlass"];
    [replacement insertSubview:group atIndex:0];
    group.frame = replacement.bounds;
    shelf = checkFloatingShelf(dock);
    assert([[platter _background] isEqual:@"NewAppearance"] && !platter.shadowView.hidden);
    assert(![replacement _background]);
    group.hidden = YES;
    render(dock);
    assert(!shelf.superview && [[replacement _background] isEqual:@"NewGlass"]);
    group.hidden = NO;
    shelf = checkFloatingShelf(dock);
    replacement.frame = CGRectZero;
    render(dock);
    assert(!shelf.superview && [[replacement _background] isEqual:@"NewGlass"]);
    replacement.frame = touch.frame;
    shelf = checkFloatingShelf(dock);
    enabled = NO;
    render(dock);
    assert(!shelf.superview && [[replacement _background] isEqual:@"NewGlass"]);
    assert(replacement.shadowView.hidden && [[group _background] isEqual:@"Group"]);
    [dock removeFromSuperview];
}

// A Dock that says where it is, as iOS 27's do.
@interface EdgeDockFixture : DockFixture
@property(nonatomic) NSUInteger dockEdge;
@property(nonatomic) UIView *dockListView;
@end
@implementation EdgeDockFixture @end

static EdgeDockFixture *edgeDock(UIView *root, CGRect frame, NSUInteger edge, const CGPoint *places, int count) {
    EdgeDockFixture *dock = [[EdgeDockFixture alloc] initWithFrame:frame];
    dock.dockEdge = edge;
    dock.backgroundView = [[UIView alloc] initWithFrame:dock.bounds];
    [dock addSubview:dock.backgroundView];
    dock.dockListView = [[UIView alloc] initWithFrame:dock.bounds];
    [dock addSubview:dock.dockListView];
    for (int i=0;i<count;i++) {
        SBIconView *icon = [[SBIconView alloc] initWithFrame:(CGRect){places[i],{60,60}}];
        icon.name = [NSString stringWithFormat:@"App %d",i];
        icon.tile = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"star.fill"]];
        icon.tile.frame = icon.bounds;
        [icon addSubview:icon.tile];
        [dock.dockListView addSubview:icon];
    }
    [root addSubview:dock];
    render(dock);
    return dock;
}

static CGPoint lightCenter(MDShelf *shelf, NSUInteger index) {
    MDReflection *strip = (MDReflection *)shelf.subviews[index];
    return [strip.light.superview convertPoint:strip.light.center toView:shelf];
}

// Each shelf has its own switch. Only the one of the iOS 6 shelf starts off.
static void testLightSwitches(void) {
    CFStringRef keys[] = {CFSTR("Classic"),CFSTR("MavericksLights"),CFSTR("ClassicLights")};
    for (int i=0;i<3;i++) CFPreferencesSetAppValue(keys[i],NULL,MDDomain);
    MDRefresh();
    assert(!classic && lights);
    CFPreferencesSetAppValue(keys[1],kCFBooleanFalse,MDDomain);
    MDRefresh();
    assert(!classic && !lights);
    CFPreferencesSetAppValue(keys[0],kCFBooleanTrue,MDDomain);
    MDRefresh();
    assert(classic && !lights);
    CFPreferencesSetAppValue(keys[2],kCFBooleanTrue,MDDomain);
    MDRefresh();
    assert(classic && lights);
    for (int i=0;i<3;i++) CFPreferencesSetAppValue(keys[i],NULL,MDDomain);
    CFPreferencesAppSynchronize(MDDomain);
}

static void testPlaces(UIView *root) {
    enabled = reflections = lights = bounce = mavericksLabels = YES;
    classic = NO;
    // At the side: a panel around the icons, lights at the outer edge, no names or
    // reflections, and jumps away from that edge.
    CGPoint column[] = {{14,100},{14,180},{14,260}};
    for (int left=0;left<2;left++) {
        EdgeDockFixture *dock = edgeDock(root,CGRectMake(left ? 0 : 300,0,88,400),left ? UIRectEdgeLeft : UIRectEdgeRight,column,3);
        MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
        assert(shelf.flat && shelf.side && shelf.onLeft == left && dock.backgroundView.hidden);
        assert(CGRectEqualToRect(shelf.frame,CGRectMake(2,88,84,244)) && shelf.subviews.count == 3);
        for (MDReflection *strip in shelf.subviews) assert(!strip.mirror && !strip.label && strip.light);
        assert(CGPointEqualToPoint(lightCenter(shelf,1),CGPointMake(left ? 3 : 81,122)));
        lights = NO;
        render(dock);
        assert(shelf.flat && shelf.superview && !shelf.subviews.count);
        lights = YES;
        render(dock);
        assert(CGPointEqualToPoint(lightCenter(shelf,1),CGPointMake(left ? 3 : 81,122)));
        [docks addObject:dock];
        MDBanner(@"App 1");
        CAKeyframeAnimation *jump = (id)[shelf.icons[1].layer animationForKey:animationKey];
        assert([jump.keyPath isEqualToString:@"position.x"]);
        assert(fabs([jump.values[1] doubleValue] - (left ? 32.4 : -32.4)) < .001);
        // Turned, it is a shelf again.
        dock.dockEdge = UIRectEdgeBottom;
        dock.frame = CGRectMake(0,300,400,100);
        for (NSUInteger i=0;i<3;i++) shelf.icons[i].frame = CGRectMake(40+i*110,14,60,60);
        render(dock);
        assert(!shelf.flat && shelf.superview == dock && ((MDReflection *)shelf.subviews[0]).mirror);
        enabled = NO;
        render(dock);
        assert(!shelf.superview && !dock.backgroundView.hidden);
        enabled = YES;
        [dock removeFromSuperview];
    }
    // Two columns: the inner one has its lights beside its icons.
    CGPoint columns[] = {{14,100},{94,100}};
    EdgeDockFixture *wide = edgeDock(root,CGRectMake(0,0,168,400),UIRectEdgeRight,columns,2);
    MDShelf *shelf = objc_getAssociatedObject(wide,&shelfKey);
    assert(CGPointEqualToPoint(lightCenter(shelf,0),CGPointMake(76,42)));
    assert(CGPointEqualToPoint(lightCenter(shelf,1),CGPointMake(161,42)));
    [wide removeFromSuperview];
    // Two rows: the shelf is under the lower one, where the names and reflections
    // are. The upper one only has lights.
    CGPoint rows[] = {{40,10},{140,10},{40,90}};
    EdgeDockFixture *tall = edgeDock(root,CGRectMake(0,300,400,180),UIRectEdgeBottom,rows,3);
    shelf = objc_getAssociatedObject(tall,&shelfKey);
    assert(!shelf.flat && fabs(CGRectGetMinY(shelf.frame)+shelf.base-150) < .001);
    MDReflection *upper = (MDReflection *)shelf.subviews[0], *lower = (MDReflection *)shelf.subviews[2];
    assert(!upper.mirror && !upper.label && upper.light && lower.mirror && lower.label && lower.light);
    assert(fabs(lightCenter(shelf,0).y+shelf.frame.origin.y-74) < .001);
    [tall removeFromSuperview];
    // No room under the icons: a panel, with lights just below them.
    CGPoint low[] = {{40,14},{140,14}};
    EdgeDockFixture *cramped = edgeDock(root,CGRectMake(0,300,400,76),UIRectEdgeBottom,low,2);
    shelf = objc_getAssociatedObject(cramped,&shelfKey);
    assert(shelf.flat && !shelf.side && CGPointEqualToPoint(lightCenter(shelf,0),CGPointMake(42,76)));
    [cramped removeFromSuperview];
    mavericksLabels = NO;
}

@interface FixtureApp : UIResponder <UIApplicationDelegate>
@end
@implementation FixtureApp
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)opts {
    (void)opts;
    app.idleTimerDisabled = YES;
    return YES;
}
@end

@interface Fixture : UIResponder <UIWindowSceneDelegate>
@property(nonatomic) UIWindow *window;
@end

@implementation Fixture
- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session
      options:(UISceneConnectionOptions *)options {
    (void)session;
    (void)options;
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = [UIViewController new];
    [self.window makeKeyAndVisible];
    dispatch_async(dispatch_get_main_queue(), ^{ [self run]; });
}
- (void)run {
    MDRefresh();
    // Whatever this simulator has saved.
    dark = darkModeOnly = mavericksLabels = classicFont = NO;
    showLabels = YES;
    UIView *root = self.window.rootViewController.view;
    DockFixture *dock = [[DockFixture alloc] initWithFrame:CGRectMake(0,300,390,110)];
    [root addSubview:dock];
    dock.backgroundView = [[UIView alloc] initWithFrame:dock.bounds];
    [dock addSubview:dock.backgroundView];
    for (int i=0;i<4;i++) {
        SBIconView *v = [[SBIconView alloc] initWithFrame:CGRectMake(30+i*90,20,60,60)];
        v.name = @[@"Chat",@"Mail",@"Music",@"Sleep"][i];
        v.tile = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"star.fill"]];
        v.tile.frame = v.bounds;
        [v addSubview:v.tile];
        [dock addSubview:v];
    }
    [docks addObject:dock];
    for (int style=0;style<2;style++) {
        classic = style;
        enabled = bounce = reflections = lights = YES;
        render(dock);
        MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
        assert(dock.backgroundView.hidden && shelf.icons.count==4 && !shelf.userInteractionEnabled);
        MDReflection *strip = shelf.subviews.firstObject;
        SBIconView *icon = (SBIconView *)shelf.icons.firstObject;
        assert(strip.mirror && strip.light && !strip.light.hidden && (strip.label != nil) == classic);
        if (classic) {
            assert([strip.label.text isEqualToString:@"Chat"]);
            icon.localizedTitle = @"  Cámara  ";
            SBIconView *wide = (SBIconView *)shelf.icons[1];
            wide.localizedTitle = @"A folder with a very long localized name";
            SBIconView *rtl = (SBIconView *)shelf.icons[2];
            rtl.localizedTitle = @"التطبيقات";
            SBIconView *native = (SBIconView *)shelf.icons.lastObject;
            native.labelView = [[UILabel alloc] initWithFrame:CGRectMake(0,60,60,15)];
            [native addSubview:native.labelView];
            render(dock);
            CGFloat edge = 0;
            for (MDReflection *item in shelf.subviews) {
                UILabel *label = item.label;
                if (item.source == native) { assert(!label); continue; }
                assert([label.font.familyName isEqualToString:[UIFont systemFontOfSize:12].familyName] && label.font.pointSize == 12);
                assert(label.numberOfLines == 1 && label.lineBreakMode == NSLineBreakByTruncatingTail);
                assert(CGColorGetAlpha(label.backgroundColor.CGColor) == 0);
                assert(CGRectGetMinX(label.frame) > edge);
                assert(fabs(CGRectGetMidX(label.frame)-CGRectGetMidX(imageRect(item.source,shelf))) < .01);
                edge = CGRectGetMaxX(label.frame);
                if (item.source == icon) assert([label.text isEqualToString:@"Cámara"]);
                if (item.source == rtl) assert([label.text isEqualToString:rtl.localizedTitle]);
                if (item.source == wide) assert(label.bounds.size.width > wide.bounds.size.width);
            }
            // The Dock uses the font of the other icons, and only the switch changes theirs.
            UIFont *stock = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
            assert(MDLabelFont(stock) == stock && !MDLabelFont(nil));
            classicFont = YES;
            assert([MDLabelFont(stock).fontName isEqualToString:@"HelveticaNeue-Bold"] && MDLabelFont(stock).pointSize == 14);
            icon.labelFont = MDLabelFont(stock);
            render(dock);
            for (MDReflection *item in shelf.subviews) {
                if (item.source == icon) assert([item.label.font isEqual:icon.labelFont]);
            }
            UIEdgeInsets uneven = UIEdgeInsetsMake(-3,-1,-9,-2), even = MDLabelInsets(icon.labelFont,uneven);
            assert(even.top == -9 && even.bottom == -9 && even.left == -1 && even.right == -2);
            assert(UIEdgeInsetsEqualToEdgeInsets(MDLabelInsets(stock,uneven),uneven));
            classicFont = NO;
            assert(UIEdgeInsetsEqualToEdgeInsets(MDLabelInsets(icon.labelFont,uneven),uneven));
            icon.labelFont = nil;
            native.labelView.hidden = YES;
            icon.localizedTitle = wide.localizedTitle = rtl.localizedTitle = nil;
            render(dock);
            strip = shelf.subviews.firstObject;
        }
        showLabels = NO;
        render(dock);
        for (MDReflection *entry in shelf.subviews) {
            assert(entry.mirror && !entry.label && entry.light);
        }
        classic = !style;
        render(dock);
        for (MDReflection *entry in shelf.subviews) {
            assert(entry.mirror && !entry.label && entry.light);
        }
        // Mavericks names sit beside the lights, black on pale glass and white on
        // dark, and follow the system only when asked to.
        classic = darkIconsOnly = glassy = glassIconsOnly = NO;
        mavericksLabels = YES;
        for (int option=0;option<4;option++) {
            dark = option & 1;
            darkModeOnly = option & 2;
            for (int mode=UIUserInterfaceStyleLight;mode<=UIUserInterfaceStyleDark;mode++) {
                root.window.overrideUserInterfaceStyle = mode;
                [root.window layoutIfNeeded];
                BOOL night = dark && (!darkModeOnly || mode == UIUserInterfaceStyleDark);
                if (mode == UIUserInterfaceStyleLight) render(dock);
                assert(shelfStyle(shelf) == (night ? MDStyleDarkMavericks : MDStyleMavericks));
                for (MDReflection *entry in shelf.subviews) {
                    assert(entry.label && entry.light && CGRectGetMaxY(entry.label.frame) <= CGRectGetMinY(entry.light.frame));
                    assert([entry.label.textColor isEqual:night ? UIColor.whiteColor : UIColor.blackColor]);
                    assert((entry.label.shadowColor != nil) == night);
                }
            }
        }
        // Dark icons can count instead of the system, and glass icons before both.
        SBIconController *look = [SBIconController sharedInstance];
        darkModeOnly = YES;
        glassIconsOnly = YES;
        for (int option=0;option<32;option++) {
            dark = option & 1;
            darkIconsOnly = option & 2;
            glassy = option & 4;
            look.dark = option & 8;
            look.hasGlass = option & 16;
            look.tintColor = look.hasGlass && look.dark ? UIColor.orangeColor : nil;
            BOOL night = darkIconsOnly ? look.dark : root.window.overrideUserInterfaceStyle == UIUserInterfaceStyleDark;
            MDStyle expected = glassy && look.hasGlass ? MDStyleGlassy : dark && night ? MDStyleDarkMavericks : MDStyleMavericks;
            [shelf updateStyle];
            assert(shelf.style == expected);
            assert(shelf.glassTint == (expected == MDStyleGlassy ? look.tintColor : nil));
            for (MDReflection *entry in shelf.subviews) {
                assert([entry.label.textColor isEqual:expected == MDStyleMavericks ? UIColor.blackColor : UIColor.whiteColor]);
            }
        }
        glassIconsOnly = NO;
        look.hasGlass = look.dark = NO;
        look.tintColor = nil;
        assert(shelfStyle(shelf) == MDStyleGlassy);
        darkIconsOnly = glassy = NO;
        classic = YES;
        assert(shelfStyle(shelf) == MDStyleClassic);
        root.window.overrideUserInterfaceStyle = UIUserInterfaceStyleUnspecified;
        dark = darkModeOnly = mavericksLabels = NO;
        classic = style;
        showLabels = YES;
        render(dock);
        strip = shelf.subviews.firstObject;
        assert(classic ? strip.label != nil : strip.light != nil);
        MDBanner(@"Other");
        assert(![icon.layer animationForKey:animationKey]);
        MDBanner(@"Chat");
        assert([icon.layer animationForKey:animationKey]);
        assert(![shelf.icons.lastObject.layer animationForKey:animationKey]);
        GBPhysicsStageView *stage = [[GBPhysicsStageView alloc] initWithFrame:root.bounds];
        [root addSubview:stage];
        UIView *sprite = [[UIView alloc] initWithFrame:[icon convertRect:icon.bounds toView:stage]];
        [stage addSubview:sprite];
        icon.alpha = 0;
        assert(strip.sprite == sprite && ![icon.layer animationForKey:animationKey]);
        MDBanner(@"Chat");
        assert(![icon.layer animationForKey:animationKey]);
        sprite.transform = CGAffineTransformMake(0,1,-1,0,17,-5);
        [shelf updateMotion:nil];
        assert(CGAffineTransformEqualToTransform(strip.mirror.transform,CGAffineTransformMake(0,-1,-1,0,17,5)));
        assert((classic ? strip.label : strip.light).alpha == 0);
        sprite.transform = CGAffineTransformMakeTranslation(-30,-150);
        [shelf updateMotion:nil];
        assert(strip.mirror.alpha == 0);
        render(dock);
        strip = shelf.subviews.firstObject;
        assert(strip.sprite == sprite);
        [stage removeFromSuperview];
        icon.alpha = 1;
        [shelf updateMotion:nil];
        assert(strip.mirror.alpha == 1 && !strip.hidden && !shelf.motion && (classic ? strip.label : strip.light).alpha == 1);
        icon.alpha = 0;
        assert(strip.hidden);
        icon.alpha = 1;
        assert(!strip.hidden);
        // Include Dock Icons off. A whole page can move independently of
        // the four stationary Dock icons, including after a Dock relayout.
        [root addSubview:stage];
        [sprite removeFromSuperview];
        NSMutableArray<UIView *> *page = [NSMutableArray array];
        for (int i=0;i<20;i++) {
            SBIconView *item = [[SBIconView alloc] initWithFrame:CGRectMake(20+(i%4)*88,10+(i/4)*60,52,52)];
            item.tile = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"heart.fill"]];
            item.tile.frame = item.bounds;
            [item addSubview:item.tile];
            [root addSubview:item];
            [page addObject:item];
            UIView *moving = [[UIView alloc] initWithFrame:item.frame];
            [stage addSubview:moving];
            item.alpha = 0;
            moving.transform = CGAffineTransformMakeTranslation(12,380-CGRectGetMaxY(item.frame));
        }
        assert(shelf.subviews.count == 24);
        render(dock);
        [shelf updateMotion:nil];
        assert(shelf.subviews.count == 24);
        NSUInteger count = 0;
        for (MDReflection *entry in shelf.subviews) {
            if (!entry.fromPage) continue;
            count++;
            assert(!entry.hidden && entry.mirror.alpha == 1 && !entry.label && !entry.light);
            assert(fabs(entry.mirror.transform.tx-12) < .001 && fabs(entry.mirror.transform.ty) < .001);
            entry.sprite.transform = CGAffineTransformIdentity;
        }
        assert(count == 20);
        [shelf updateMotion:nil];
        for (MDReflection *entry in shelf.subviews) if (entry.fromPage) assert(entry.hidden);
        // Now let gravity take the Dock as well. Every source should have
        // exactly one reflection, including after toggling reflections.
        for (UIView *source in shelf.icons) {
            UIView *moving = [[UIView alloc] initWithFrame:[source convertRect:source.bounds toView:stage]];
            [stage addSubview:moving];
            source.alpha = 0;
        }
        reflections = NO;
        render(dock);
        assert(shelf.subviews.count == 4);
        reflections = YES;
        render(dock);
        for (UIView *moving in stage.subviews) {
            moving.transform = CGAffineTransformMakeTranslation(-10,380-moving.layer.position.y-moving.bounds.size.height/2);
        }
        [shelf updateMotion:nil];
        assert(shelf.subviews.count == 24);
        for (MDReflection *entry in shelf.subviews) {
            assert(entry.mirror && entry.sprite && !entry.hidden && entry.mirror.alpha > .99);
            assert(fabs(entry.mirror.transform.tx+10) < .001);
        }
        for (UIView *source in shelf.icons) source.alpha = 1;
        for (UIView *item in page) { item.alpha = 1; [item removeFromSuperview]; }
        [stage removeFromSuperview];
        [shelf updateMotion:nil];
        assert(!shelf.motion && shelf.subviews.count == 4);
        reflections = bounce = NO;
        render(dock);
        strip = shelf.subviews.firstObject;
        assert(!strip.mirror && strip.light && (strip.label != nil) == classic);
        // At the front edge of either shelf.
        assert(fabs(CGRectGetMaxY([strip.light convertRect:strip.light.bounds toView:shelf]) - CGRectGetMaxY(shelf.bounds)) < .001);
        lights = NO;
        render(dock);
        strip = shelf.subviews.firstObject;
        assert(!strip.light && (strip.label != nil) == classic);
        MDBanner(@"Chat");
        assert(![icon.layer animationForKey:animationKey]);
        enabled = NO;
        render(dock);
        assert(!dock.backgroundView.hidden && !shelf.superview);
    }
    // iOS 26/27 Liquid Glass Dock: backgroundView (_glassView) contains the
    // dock icon list as a descendant, so hiding it would hide all dock icons.
    GlassDockFixture *glassDock = [[GlassDockFixture alloc] initWithFrame:CGRectMake(0,300,402,120)];
    [root addSubview:glassDock];
    glassDock.backgroundView = [[GlassBackgroundFixture alloc] initWithFrame:CGRectMake(17,0,368,103)];
    [glassDock addSubview:glassDock.backgroundView];
    [glassDock _applyGlass];
    assert([glassDock.backgroundView _background] != nil);
    for (int i=0;i<2;i++) {
        SBIconView *v = [[SBIconView alloc] initWithFrame:CGRectMake(108+i*88,20,64,64)];
        v.name = @[@"Safari",@"Messages"][i];
        v.tile = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"star.fill"]];
        v.tile.frame = v.bounds;
        [v addSubview:v.tile];
        [glassDock.backgroundView addSubview:v];
    }
    [docks addObject:glassDock];
    enabled = reflections = lights = bounce = YES;
    classic = NO;
    render(glassDock);
    MDShelf *glassShelf = objc_getAssociatedObject(glassDock,&shelfKey);
    assert(glassShelf && glassShelf.superview == glassDock && glassShelf.stockContainsIcons);
    assert(!glassDock.backgroundView.hidden && [glassDock.backgroundView _background] == nil);
    assert([glassDock.subviews indexOfObject:glassShelf] < [glassDock.subviews indexOfObject:glassDock.backgroundView]);
    assert(glassShelf.icons.count == 2 && glassShelf.subviews.count == 2);
    NSInteger beforeApply = glassDock.applyGlassCount;
    [glassDock _applyGlass];
    assert(glassDock.applyGlassCount == beforeApply + 1);
    assert([glassDock.backgroundView _background] == nil);
    enabled = NO;
    render(glassDock);
    assert(!glassShelf.superview && !glassDock.backgroundView.hidden);
    assert([glassDock.backgroundView _background] != nil);
    assert(glassDock.applyGlassCount == beforeApply + 2);
    testFloatingDock(root);
    testPlaces(root);
    testLightSwitches();
    puts("PASS UIKit side Docks, several rows and columns, cramped Docks, localized labels, spacing, native fallback, shelf, iOS 26/27 glass container, floating iPad Docks, banner matching, 20 page icons, Graviboard handoff, rotation, fade, restore, and toggles");
    fflush(stdout);
    exit(0);
}
@end
int main(int argc,char **argv) {
    @autoreleasepool { return UIApplicationMain(argc,argv,nil,NSStringFromClass(FixtureApp.class)); }
}
