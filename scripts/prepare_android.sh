#!/usr/bin/env bash
# Creates the android/ folder and applies the app name and internet permission.
set -e
flutter create . --platforms=android --org com.godspeed --project-name god_speed
rm -f test/widget_test.dart  # the template test that "create" adds
M=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="god_speed"/android:label="GOD-SPEED"/' "$M"
grep -q 'android.permission.INTERNET' "$M" || \
  sed -i 's#<application#<uses-permission android:name="android.permission.INTERNET"/>\n    <application#' "$M"
