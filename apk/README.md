# PDF Canvas

A Flutter Android app for arranging and reading multiple PDFs in a scrollable,
dot-grid workspace. Import multiple files at once, drag each document by its
header, scroll and zoom PDFs independently, and add notes that stay on the
canvas. Named workspaces automatically save their PDFs, positions, page/zoom
state, notes, and canvas position for reopening later.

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
