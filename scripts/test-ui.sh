#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
: "${SIMULATOR_ID:?Choose an available iOS simulator}"
app=build/DockFixture.app
mkdir -p "$app"
cat > "$app/Info.plist" <<'PLIST'
{
 CFBundleIdentifier = "org.example.MavericksDockFixture";
 CFBundleExecutable = DockFixture;
 CFBundleName = DockFixture;
 CFBundlePackageType = APPL;
 CFBundleVersion = 1;
 CFBundleShortVersionString = "1.0";
 UILaunchScreen = {};
 UIApplicationSceneManifest = {
     UISceneConfigurations = {
         UIWindowSceneSessionRoleApplication = ({
             UISceneConfigurationName = Fixture;
             UISceneDelegateClassName = Fixture;
         });
     };
 };
 UIStatusBarHidden = YES;
 UIViewControllerBasedStatusBarAppearance = NO;
}
PLIST
plutil -convert binary1 "$app/Info.plist"
plutil -insert UIDeviceFamily -json '[1,2]' "$app/Info.plist"
plutil -replace UIStatusBarHidden -bool YES "$app/Info.plist"
plutil -replace UIViewControllerBasedStatusBarAppearance -bool NO "$app/Info.plist"
xcrun --sdk iphonesimulator clang -target "$(uname -m)-apple-ios15.0-simulator" \
 -fobjc-arc -Wall -Wextra -Werror -framework UIKit -framework Foundation \
 -framework CoreGraphics -framework QuartzCore Tests/UIKit.m -o "$app/DockFixture"
xcrun simctl install "$SIMULATOR_ID" "$app"
xcrun simctl launch --console "$SIMULATOR_ID" org.example.MavericksDockFixture >build/ui.log
cat build/ui.log
grep -q '^PASS UIKit' build/ui.log
