# PDF Canvas

PDF Canvas is a Flutter app for arranging and reading multiple PDF documents on a shared, scrollable canvas. Each PDF sits in its own movable, resizable viewer, so you can lay out documents alongside notes and pick up where you left off.

## Features

- Import one or more PDF files into a workspace.
- Arrange PDFs as floating windows on a dotted canvas; drag a window by its title bar, resize it from the corner, bring it to the front, or close it.
- Read each PDF independently, scroll through its pages, and pinch to zoom.
- Add, edit, and move a sticky note on the canvas.
- Use the bottom-right minimap to see the full workspace and click or drag to navigate.
- Create and switch between named workspaces.
- Automatically save workspace contents and restore them later, including imported PDFs, window positions and sizes, page and zoom state, notes, and canvas position. Use **Save** to save immediately.
- Store PDFs and workspace data locally on the device; no account or cloud sync is configured.

Made by @sjx · Dec 2026.

### Support Added for Windows(10,11) , Linux(Debian) 18-12-26

## Tech stack

- **Flutter** with **Dart** (SDK `>=3.13.0 <4.0.0`, Flutter `>=3.47.0`)
- **Material 3** UI using `material_ui`
- `file_picker` for selecting PDFs
- `pdfrx` for PDF viewing
- `path_provider` for app document storage
- `shared_preferences` for saved workspace data
- **Android** build via Gradle; the GitHub Actions build uses Java 17

## Build the Android APK

Install Flutter 3.47 or newer and the Android SDK, then run from the repository root:

```sh
./apk/build-apk.sh
```

The script installs Dart dependencies, builds ABI-specific APKs, and copies the smaller ARM64 APK to `apk/PdfCanvas.apk`. Other architectures are in `apk/build/app/outputs/flutter-apk/`. To build a debug APK instead:

```sh
./apk/build-apk.sh debug
```

Install the generated APK on a connected Android device with Android platform tools:

```sh
adb install -r apk/PdfCanvas.apk
```

## Desktop builds

The GitHub Actions workflow also builds Windows x64 and Linux x64 packages.
Download `pdf-canvas-windows` for the complete Windows app bundle (the `.exe`
requires its neighboring runtime files), or `pdf-canvas-linux` for the `.deb`
installer. Both artifacts are available from the workflow run.

For local builds, install the Flutter desktop toolchain and run
`flutter build windows --release` or `flutter build linux --release` from `apk/`.

## Use the app

1. Tap **Open PDFs** and select one or more PDF files.
2. Drag a document by its title bar to position it. Drag its resize handle to change its window size.
3. Scroll or pinch inside a PDF viewer to navigate pages and zoom. Drag empty canvas space to pan around.
4. Use the note button to add or edit a canvas note; drag the note by its header to reposition it.
5. Open **Workspaces** to create a named workspace or switch between saved workspaces. Changes save automatically; tap the save icon to save immediately.

## Development

Run these commands from `apk/` to fetch dependencies, analyze the Dart code, and run tests:

```sh
flutter pub get
flutter analyze
flutter test
```

The GitHub Actions workflow runs analysis and tests and builds Android, Windows,
and Linux release artifacts on relevant pushes and pull requests, or when
manually triggered. Download `pdf-canvas-apk`, `pdf-canvas-windows`, or
`pdf-canvas-linux` from a completed workflow run (retained for 30 days).

## Project layout

- `apk/lib/main.dart` — Flutter app and PDF canvas implementation
- `apk/test/` — widget tests
- `apk/android/` — Android project configuration
- `apk/windows/` and `apk/linux/` — desktop runner configuration
- `.github/workflows/build-pdf-canvas.yml` — CI checks and platform builds
