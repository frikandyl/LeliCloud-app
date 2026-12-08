#!/usr/bin/env python3
"""Past de door `flutter create` gemaakte Android- en iOS-mappen aan voor LeliCloud.

Gebruik (in GitHub Actions):
    python3 ci/patch_platforms.py android
    python3 ci/patch_platforms.py ios        # Info.plist + deployment target
    python3 ci/patch_platforms.py podfile    # na 'flutter build ios --config-only'

Zo hoeven we de (grote, automatisch gegenereerde) platformmappen niet in git te bewaren.
"""
import pathlib
import plistlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
IOS_TARGET = "13.0"


def sub(path: pathlib.Path, pattern: str, repl: str, required=True, count=1, flags=0):
    text = path.read_text()
    new, n = re.subn(pattern, repl, text, count=count, flags=flags)
    if n == 0 and required:
        sys.exit(f"Patroon niet gevonden in {path}: {pattern}")
    path.write_text(new)
    print(f"  {path.relative_to(ROOT)}: {pattern[:50]}… ({n}x)")


def android():
    print("Android aanpassen")
    man = ROOT / "android/app/src/main/AndroidManifest.xml"
    perms = """
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>
    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
    <uses-permission android:name="android.permission.READ_MEDIA_VIDEO"/>
    <uses-permission android:name="android.permission.READ_MEDIA_VISUAL_USER_SELECTED"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
    <uses-permission android:name="android.permission.ACCESS_MEDIA_LOCATION"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.WAKE_LOCK"/>
"""
    if "READ_MEDIA_IMAGES" not in man.read_text():
        sub(man, r"(<manifest[^>]*>)", r"\1" + perms.replace("\\", "\\\\"))
    sub(man, r'android:label="[^"]*"', 'android:label="LeliCloud"')
    if "requestLegacyExternalStorage" not in man.read_text():
        sub(man, r"<application", '<application\n        android:requestLegacyExternalStorage="true"')

    # app/build.gradle (Groovy) of build.gradle.kts (Kotlin), afhankelijk van de Flutter-versie
    gradle = ROOT / "android/app/build.gradle"
    if not gradle.exists():
        gradle = ROOT / "android/app/build.gradle.kts"
    sub(gradle, r"minSdk\s*=?\s*flutter\.minSdkVersion", "minSdk = 23", required=False)
    sub(gradle, r"compileSdk\s*=?\s*flutter\.compileSdkVersion", "compileSdk = 35", required=False)

    # Nieuwere Android Gradle Plugin + Kotlin, nodig voor de plugins (photo_manager e.d.)
    settings = ROOT / "android/settings.gradle"
    if not settings.exists():
        settings = ROOT / "android/settings.gradle.kts"
    sub(settings, r'(id\s*\(?"com\.android\.application"\)?\s*version\s*)"[^"]+"', r'\1"8.3.2"', required=False)
    sub(settings, r'(id\s*\(?"org\.jetbrains\.kotlin\.android"\)?\s*version\s*)"[^"]+"', r'\1"1.9.24"', required=False)
    wrapper = ROOT / "android/gradle/wrapper/gradle-wrapper.properties"
    sub(wrapper, r"gradle-[0-9.]+-(all|bin)\.zip", r"gradle-8.5-all.zip", required=False)
    # Opstartscherm: navy achtergrond (sluit naadloos aan op het geanimeerde opstartscherm in de app)
    navy = '<item><color android:color="#0B1530"/></item>'
    for d in ("drawable", "drawable-v21"):
        lb = ROOT / f"android/app/src/main/res/{d}/launch_background.xml"
        if lb.exists():
            sub(lb, r'<item android:drawable="[^"]*"\s*/>', navy, required=False)
    v31 = ROOT / "android/app/src/main/res/values-v31"
    v31.mkdir(parents=True, exist_ok=True)
    (v31 / "styles.xml").write_text("""<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Android 12+: systeem-opstartscherm met het app-icoon op navy -->
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">@drawable/launch_background</item>
        <item name="android:windowSplashScreenBackground">#0B1530</item>
        <item name="android:windowSplashScreenIconBackgroundColor">#0B1530</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">?android:colorBackground</item>
    </style>
</resources>
""")
    print("  opstartscherm: navy")
    props = ROOT / "android/gradle.properties"
    text = props.read_text()
    if "suppressUnsupportedCompileSdk" not in text:
        props.write_text(text.rstrip() + "\nandroid.suppressUnsupportedCompileSdk=35\n")
    print("Android klaar")


def ios():
    print("iOS aanpassen")
    plist_path = ROOT / "ios/Runner/Info.plist"
    with plist_path.open("rb") as f:
        p = plistlib.load(f)
    p["CFBundleDisplayName"] = "LeliCloud"
    p["CFBundleName"] = "LeliCloud"
    p["NSPhotoLibraryUsageDescription"] = "LeliCloud maakt een back-up van je foto's en video's op je eigen server."
    p["NSPhotoLibraryAddUsageDescription"] = "LeliCloud kan foto's uit je cloud op je telefoon bewaren."
    p["PHPhotoLibraryPreventAutomaticLimitedAccessAlert"] = True
    p["ITSAppUsesNonExemptEncryption"] = False
    with plist_path.open("wb") as f:
        plistlib.dump(p, f)
    print("  Info.plist bijgewerkt")
    # Opstartscherm: navy achtergrond in plaats van wit
    ls = ROOT / "ios/Runner/Base.lproj/LaunchScreen.storyboard"
    if ls.exists():
        sub(ls, r'<color key="backgroundColor"[^>]*/>',
            '<color key="backgroundColor" red="0.0431" green="0.0824" blue="0.1882" alpha="1" colorSpace="custom" customColorSpace="sRGB"/>',
            required=False, count=0)
    pbx = ROOT / "ios/Runner.xcodeproj/project.pbxproj"
    sub(pbx, r"IPHONEOS_DEPLOYMENT_TARGET = [0-9.]+;", f"IPHONEOS_DEPLOYMENT_TARGET = {IOS_TARGET};", count=0)
    print("iOS klaar")


def podfile():
    pod = ROOT / "ios/Podfile"
    if not pod.exists():
        sys.exit("ios/Podfile bestaat nog niet (eerst 'flutter build ios --config-only' draaien)")
    sub(pod, r"#?\s*platform :ios, '[0-9.]+'", f"platform :ios, '{IOS_TARGET}'")
    if "IPHONEOS_DEPLOYMENT_TARGET" not in pod.read_text():
        sub(pod, r"(flutter_additional_ios_build_settings\(target\))",
            r"\1\n    target.build_configurations.each do |config|\n      config.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '" + IOS_TARGET + r"'\n    end")
    print("Podfile klaar")


if __name__ == "__main__":
    {"android": android, "ios": ios, "podfile": podfile}[sys.argv[1]]()
