#!/usr/bin/env bash
# Generates the Android platform folder and applies the required patches.
# Usage:  bash setup_android.sh      (Flutter SDK must be installed)
set -euo pipefail

BACKUP="$(mktemp -d)"
cp -r lib "$BACKUP/lib"
cp pubspec.yaml "$BACKUP/pubspec.yaml"
flutter create --platforms=android --org ir.kashan --project-name kashan_power .
# keep our own sources/pubspec; drop the generated sample test
rm -rf lib && cp -r "$BACKUP/lib" lib
cp "$BACKUP/pubspec.yaml" pubspec.yaml
rm -f test/widget_test.dart
flutter pub get

python3 - <<'PY'
import glob, re

# 1) Manifest: notification permissions + app label
m = "android/app/src/main/AndroidManifest.xml"
s = open(m, encoding="utf-8").read()
perms = (
    '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n'
    '    <uses-permission android:name="android.permission.INTERNET"/>\n'
    '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>\n'
)
if "POST_NOTIFICATIONS" not in s:
    s = s.replace("<application", perms + "    <application", 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="برق کاشان"', s, count=1)
open(m, "w", encoding="utf-8").write(s)

# 2) Gradle: core library desugaring (required by flutter_local_notifications)
for g in glob.glob("android/app/build.gradle*"):
    s = open(g, encoding="utf-8").read()
    if "coreLibraryDesugaring" in s:
        continue
    if g.endswith(".kts"):
        s = s.replace("compileOptions {", "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
    else:
        s = s.replace("compileOptions {", "compileOptions {\n        coreLibraryDesugaringEnabled true", 1)
        s += "\ndependencies {\n    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'\n}\n"
    open(g, "w", encoding="utf-8").write(s)
print("patched")
PY

echo "Done. Now run:  flutter analyze && flutter test && flutter build apk --release"
