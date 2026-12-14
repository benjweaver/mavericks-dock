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
        enabled = bounce = reflections = YES;
        render(dock);
        MDShelf *shelf = objc_getAssociatedObject(dock,&shelfKey);
        assert(dock.backgroundView.hidden && shelf.icons.count==4 && !shelf.userInteractionEnabled);
        MDReflection *strip = shelf.subviews.firstObject;
        SBIconView *icon = (SBIconView *)shelf.icons.firstObject;
        assert(strip.mirror && strip.marker && !strip.marker.hidden);
        assert([strip.marker isKindOfClass:UILabel.class] == classic);
        if (classic) {
            assert([[(UILabel *)strip.marker text] isEqualToString:@"Chat"]);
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
                UILabel *label = (UILabel *)item.marker;
                if (item.source == native) { assert(!label); continue; }
                assert(label.numberOfLines == 1 && label.lineBreakMode == NSLineBreakByTruncatingTail);
                assert(CGColorGetAlpha(label.backgroundColor.CGColor) == 0);
                assert(CGRectGetMinX(label.frame) > edge);
                assert(fabs(CGRectGetMidX(label.frame)-CGRectGetMidX(imageRect(item.source,shelf))) < .01);
                edge = CGRectGetMaxX(label.frame);
                if (item.source == icon) assert([label.text isEqualToString:@"Cámara"]);
                if (item.source == rtl) assert([label.text isEqualToString:rtl.localizedTitle]);
                if (item.source == wide) assert(label.bounds.size.width > wide.bounds.size.width);
            }
            native.labelView.hidden = YES;
            icon.localizedTitle = wide.localizedTitle = rtl.localizedTitle = nil;
            render(dock);
            strip = shelf.subviews.firstObject;
        }
        showLabels = NO;
        render(dock);
        for (MDReflection *entry in shelf.subviews) {
            assert(entry.mirror && (classic ? !entry.marker : entry.marker != nil));
        }
        classic = !style;
        render(dock);
        for (MDReflection *entry in shelf.subviews) {
            assert(entry.mirror && (classic ? !entry.marker : entry.marker != nil));
        }
        classic = style;
        showLabels = YES;
        render(dock);
        strip = shelf.subviews.firstObject;
        assert(strip.marker);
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
        assert(strip.marker.alpha == 0);
        sprite.transform = CGAffineTransformMakeTranslation(-30,-150);
        [shelf updateMotion:nil];
        assert(strip.mirror.alpha == 0);
        render(dock);
        strip = shelf.subviews.firstObject;
        assert(strip.sprite == sprite);
        [stage removeFromSuperview];
        icon.alpha = 1;
        [shelf updateMotion:nil];
        assert(strip.mirror.alpha == 1 && !strip.hidden && !shelf.motion && strip.marker.alpha == 1);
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
            assert(!entry.hidden && entry.mirror.alpha == 1 && !entry.marker);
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
        assert(!strip.mirror && strip.marker);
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
    enabled = reflections = bounce = YES;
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
    puts("PASS UIKit localized labels, spacing, native fallback, shelf, iOS 26/27 glass container, banner matching, 20 page icons, Graviboard handoff, rotation, fade, restore, and toggles");
    fflush(stdout);
    exit(0);
}
@end
int main(int argc,char **argv) {
    @autoreleasepool { return UIApplicationMain(argc,argv,nil,NSStringFromClass(FixtureApp.class)); }
}
