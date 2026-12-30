#import "Shelf.h"
#import <objc/runtime.h>
#import <notify.h>

@interface NSObject (MDBannerRequest)
- (NSString *)sectionIdentifier;
@end

%group Phone
%hook SBDockView
- (void)layoutSubviews {
    %orig;
    MDLayout((UIView *)self);
}
%end
%end

%group Glass
%hook SBDockView
- (void)_applyGlass {
    %orig;
    MDDockGlassApplied((UIView *)self);
}
%end
%end

// SpringBoard gives the Dock its glass again when light or dark mode changes.
%group ModeGlass
%hook SBDockView
- (void)_updateBackgroundUserInterfaceStyle {
    %orig;
    MDDockGlassApplied((UIView *)self);
}
%end
%end

%group Floating
%hook SBFloatingDockView
- (void)layoutSubviews {
    %orig;
    MDLayout((UIView *)self);
}
%end
%end

%group List
%hook SBDockIconListView
- (void)layoutSubviews {
    %orig;
    UIView *view = [(UIView *)self superview];
    while (view) {
        if ([view isKindOfClass:NSClassFromString(@"SBDockView")] ||
            [view isKindOfClass:NSClassFromString(@"SBFloatingDockView")]) {
            MDLayout(view);
            break;
        }
        view = view.superview;
    }
}
%end
%end

%group Visibility
%hook SBIconView
- (void)setAlpha:(CGFloat)value {
    %orig;
    MDAlphaChanged((UIView *)self);
}
%end
%end

// Home Screen, folders, App Library, and Dock all ask their layout for this.
%group Font
%hook SBIconListGridLayout
- (UIFont *)labelFontForContentSizeCategory:(NSString *)category options:(NSUInteger)options {
    return MDLabelFont(%orig);
}
%end
%end

%group Insets
%hook SBIconLabelImageParametersBuilder
+ (UIEdgeInsets)insetsForFont:(UIFont *)font {
    return MDLabelInsets(font, %orig);
}
%end
%end

%group Running
%hook SBApplication
- (void)_setInternalProcessState:(id)state {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{ MDRefreshLights(); });
}
%end
%end

%group Banners
%hook SBNotificationBannerDestination
- (void)postNotificationRequest:(id)request {
    %orig;
    if ([request respondsToSelector:@selector(sectionIdentifier)]) {
        NSString *section = [request sectionIdentifier];
        if ([section isKindOfClass:NSString.class] && section.length) {
            dispatch_async(dispatch_get_main_queue(), ^{ MDBanner(section); });
        }
    }
}
%end
%end

static BOOL MDVoidMethod(NSString *name, SEL selector, unsigned arguments) {
    Method method = class_getInstanceMethod(NSClassFromString(name), selector);
    if (!method || method_getNumberOfArguments(method) != arguments) return NO;
    char type[16];
    method_getReturnType(method, type, sizeof(type));
    if (type[0] != 'v') return NO;
    if (arguments == 3) {
        method_getArgumentType(method, 2, type, sizeof(type));
        return type[0] == '@';
    }
    return YES;
}

%ctor {
    @autoreleasepool {
        MDRefresh();
        int token;
        notify_register_dispatch("dev.benjweaver.mavericksdock.preferences/changed",
            &token, dispatch_get_main_queue(), ^(int unused) {
                (void)unused;
                MDRefresh();
            });
        // The names in the Dock keep the size of the other icons' names.
        [NSNotificationCenter.defaultCenter addObserverForName:UIContentSizeCategoryDidChangeNotification
            object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *unused) {
                (void)unused;
                MDLayoutDocks();
            }];
        if (MDVoidMethod(@"SBDockView", @selector(layoutSubviews), 2)) {
            %init(Phone);
        }
        if (MDVoidMethod(@"SBDockView", NSSelectorFromString(@"_applyGlass"), 2)) {
            %init(Glass);
        }
        if (MDVoidMethod(@"SBDockView", NSSelectorFromString(@"_updateBackgroundUserInterfaceStyle"), 2)) {
            %init(ModeGlass);
        }
        if (MDVoidMethod(@"SBFloatingDockView", @selector(layoutSubviews), 2)) {
            %init(Floating);
        }
        if (MDVoidMethod(@"SBDockIconListView", @selector(layoutSubviews), 2)) {
            %init(List);
        }
        Method alpha = class_getInstanceMethod(NSClassFromString(@"SBIconView"), @selector(setAlpha:));
        if (alpha && method_getNumberOfArguments(alpha) == 3) {
            char type[16];
            method_getArgumentType(alpha, 2, type, sizeof(type));
            if (type[0] == 'd') {
                %init(Visibility);
            }
        }
        Method font = class_getInstanceMethod(NSClassFromString(@"SBIconListGridLayout"),
            NSSelectorFromString(@"labelFontForContentSizeCategory:options:"));
        if (font && method_getNumberOfArguments(font) == 4) {
            char type[16];
            method_getReturnType(font, type, sizeof(type));
            if (type[0] == '@') {
                %init(Font);
            }
        }
        Method insets = class_getClassMethod(NSClassFromString(@"SBIconLabelImageParametersBuilder"),
            NSSelectorFromString(@"insetsForFont:"));
        if (insets && method_getNumberOfArguments(insets) == 3) {
            char type[64];
            method_getReturnType(insets, type, sizeof(type));
            if (!strcmp(type, @encode(UIEdgeInsets))) {
                %init(Insets);
            }
        }
        if (MDVoidMethod(@"SBApplication", NSSelectorFromString(@"_setInternalProcessState:"), 3)) {
            %init(Running);
        }
        if (MDVoidMethod(@"SBNotificationBannerDestination", NSSelectorFromString(@"postNotificationRequest:"), 3)) {
            %init(Banners);
        }
    }
}
