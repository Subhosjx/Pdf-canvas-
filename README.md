# PDF Canvas

PDF Canvas is a Flutter app for arranging and reading multiple PDF documents on a shared, scrollable canvas. Each PDF sits in its own movable, resizable viewer, so you can lay out documents alongside notes and pick up where you left off.

## Features

```mermaid
flowchart LR
    subgraph Canvas["Dotted Workspace Canvas"]
        W1["Floating PDF Window<br/>scroll · pinch-zoom · resize"]
        W2["Floating PDF Window<br/>z-index focus · close"]
        N1["Sticky Note<br/>add · edit · move"]
    end

    MM["Bottom-Right Minimap<br/>click or drag to pan"] -.-> Canvas

    WS["Named Workspaces<br/>create · switch"] <--> Canvas
    Canvas -- "Auto-save / Manual Save" --> Local[("Local Device Storage<br/>PDFs · layout · zoom · notes<br/>No account / No cloud")]
```

Made by @sjx · Dec 2026.

### Support Added for Windows(10,11) , Linux(Debian) 18-12-26

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://github.com/user-attachments/assets/b28749d4-2429-47c4-bc67-fb9f550805f1">
  <img src="https://github.com/user-attachments/assets/b28749d4-2429-47c4-bc67-fb9f550805f1" alt="App icon" width="80" height="80">
</picture>
<!-- <img width="267" height="720" alt="PDF Eye Blink Animation" src="https://github.com/user-attachments/assets/fe4e2c07-a888-4e9b-91b6-6dbf9cb4ee02" /> -->





## Use the app

1. Tap **Open PDFs** and select one or more PDF files.
2. Drag a document by its title bar to position it. Drag its resize handle to change its window size.
3. Scroll or pinch inside a PDF viewer to navigate pages and zoom. Drag empty canvas space to pan around.
4. Use the note button to add or edit a canvas note; drag the note by its header to reposition it.
5. Open **Workspaces** to create a named workspace or switch between saved workspaces. Changes save automatically; tap the save icon to save immediately.

```mermaid
mindmap
  root((PDF Canvas Workspace))
    Import & Windows
      Multi-PDF import
      Drag title bar
      Corner resize
      Bring to front / close
    Reading
      Independent scroll
      Pinch to zoom
    Annotations
      Sticky notes
      Create, edit, move
    Navigation
      Dotted canvas
      Minimap click/drag pan
    Persistence
      Named workspaces
      Auto-save + Save button
      Local-only, no cloud

```
##### Author - @SjxSubham

#### Download versions based on device from here
### [![Linux](https://img.shields.io/badge/Linux-FCC624?style=flat-square&logo=linux&logoColor=black)](https://github.com/Subhosjx/Pdf-canvas-/actions/runs/50363808566/artifacts/17255933716) <> [![Windows](https://img.shields.io/badge/Windows-0078D6?style=flat-square&logo=windows&logoColor=white)](https://github.com/Subhosjx/Pdf-canvas-/actions/runs/50363808566/artifacts/17255623784) <> [![Mobile App](https://img.shields.io/badge/Mobile%20App-3DDC84?style=flat-square&logo=android&logoColor=white)](https://github.com/Subhosjx/Pdf-canvas-/actions/runs/50363808566/artifacts/17256542087)
