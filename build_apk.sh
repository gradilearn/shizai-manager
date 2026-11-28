#!/usr/bin/env bash
# Membuat scaffold Android (jika belum ada), mengatur nama aplikasi, lalu build APK.
set -euo pipefail
cd "$(dirname "$0")"

command -v flutter >/dev/null || { echo "flutter tidak ditemukan di PATH"; exit 1; }

if [ ! -d android ]; then
  flutter create --platforms=android --org com.shizai --project-name shizai_manager .
fi
rm -f test/widget_test.dart   # template bawaan, merujuk MyApp yang tidak ada

# Nama aplikasi di launcher
MANIFEST=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="[^"]*"/android:label="SHIZAI MANAGER"/' "$MANIFEST"

flutter pub get
flutter analyze --no-fatal-infos --no-fatal-warnings
flutter test
flutter build apk --release

echo
echo "APK: build/app/outputs/flutter-apk/app-release.apk"
