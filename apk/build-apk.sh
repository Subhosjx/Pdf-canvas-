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
  echo "Flutter 3.47+ is required. Install Flutter and the Android SDK, then retry." >&2
  exit 1
fi

flutter pub get
flutter build apk "--$BUILD_MODE" --split-per-abi
cp "build/app/outputs/flutter-apk/app-arm64-v8a-$BUILD_MODE.apk" PdfCanvas.apk
echo "ARM64 APK saved to: $(pwd)/PdfCanvas.apk"
echo "Other ABI-specific APKs are in: $(pwd)/build/app/outputs/flutter-apk"
