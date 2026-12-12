#!/usr/bin/env sh
set -eu

cd "$(dirname "$0")"

BUILD_MODE="${1:-release}"
case "$BUILD_MODE" in
  release|debug) ;;
  *)
    echo "Usage: $0 [release|debug]" >&2
    exit 2
    ;;
esac

if ! command -v flutter >/dev/null 2>&1; then
  echo "Flutter 3.41+ is required. Install Flutter and the Android SDK, then retry." >&2
  exit 1
fi

flutter pub get
flutter build apk "--$BUILD_MODE"
cp "build/app/outputs/flutter-apk/app-$BUILD_MODE.apk" PdfCanvas.apk
echo "APK saved to: $(pwd)/PdfCanvas.apk"
