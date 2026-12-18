# PDF Canvas

A Flutter app for arranging and reading multiple PDFs in a scrollable,
dot-grid workspace. Import multiple files at once, drag each document by its
header, scroll and zoom PDFs independently, and add notes that stay on the
canvas. Named workspaces automatically save their PDFs, positions, page/zoom
state, notes, and canvas position for reopening later. A right-bottom minimap
shows the whole workspace; click or drag its viewport to navigate.

Made by @sjx · Dec 2026.

## Android

Install Flutter 3.47 or newer and the Android SDK, then run these commands from
this folder:

```sh
./build-apk.sh
```

`apk/PdfCanvas.apk` is the smaller ARM64 build. ABI-specific APKs for ARM,
32-bit ARM, and x64 devices are in `apk/build/app/outputs/flutter-apk/`.
Install the APK matching your device architecture. For a debug build, use:

```sh
./build-apk.sh debug
```

The generated ARM64 APK is copied to `apk/PdfCanvas.apk`.

## Windows and Linux

The GitHub Actions workflow builds Windows x64 and Linux x64 desktop packages.
Download `pdf-canvas-windows` for the complete runnable Windows app bundle
(including the `.exe` and required runtime files), or `pdf-canvas-linux` for
the installable `.deb` package. The `.exe` alone is not standalone; keep the
contents of its bundle together.

To build locally, enable the Flutter Windows or Linux desktop toolchain and
run `flutter build windows --release` or `flutter build linux --release` from
this folder.

The workflow also analyzes and tests the app and builds Android APKs. Download
its `pdf-canvas-apk` artifact from the completed workflow run.

To install a connected Android device with the Android platform tools:

```sh
adb install -r PdfCanvas.apk
```

## Use

- Tap **Open PDFs** to select one or several PDF files.
- Drag a PDF by its title bar to arrange the canvas; drag the bottom-right
  handle to resize its floating window. Scroll pages and pinch to zoom
  independently inside each viewer. Drag blank canvas space to pan it.
- Tap the note button in the top bar to edit a canvas note. Saved notes appear as
  a draggable sticky note.
- Use **Workspaces** to switch between saved workspaces or create a new one.
- Workspace changes save automatically; tap the save button to save immediately.
