# PDF Canvas

A Flutter Android app for arranging and reading multiple PDFs in a scrollable,
dot-grid workspace. Import multiple files at once, drag each document by its
header, pinch to zoom inside a PDF, and add notes that stay on the canvas.

## Build an installable APK

Install Flutter 3.47 or newer and the Android SDK, then run these commands from
this folder:

```sh
./build-apk.sh
```

The installable APK will be `apk/PdfCanvas.apk`. For a debug build, replace
the default mode with:

```sh
./build-apk.sh debug
```

Either mode copies its APK to `apk/PdfCanvas.apk`.

The GitHub Actions workflow also builds and tests the app on pull requests and
updates to `main`. Download its `pdf-canvas-apk` artifact from the completed
workflow run.

The test APK is signed with Android's debug key for device installation. Use a
private release key before distributing the app beyond testing.

To install a connected Android device with the Android platform tools:

```sh
adb install -r PdfCanvas.apk
```

## Use

- Tap **Open PDFs** to select one or several PDF files.
- Drag a PDF by its top bar to arrange the canvas; pinch inside its page to zoom.
- Tap the note button in the top bar to edit a canvas note. Saved notes appear as
  a draggable sticky note.
- Scroll the workspace horizontally or vertically to move around the canvas.
