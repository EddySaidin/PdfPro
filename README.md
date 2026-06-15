# PDF Pro

Professional PDF editor for Windows desktop — Flutter UI with a **Python OCR backend** (OCRmyPDF + PyMuPDF) for Acrobat Pro–style searchable PDFs and text editing.

## Features

- PDF viewing with zoom, page navigation, and thumbnail sidebar
- **OCR / searchable PDFs** via Python backend (OCRmyPDF)
- **Edit Text** — click words to replace (PyMuPDF text layer + overlay flatten on save)
- Annotations: highlight, underline, strikethrough, notes, freehand, shapes
- Built-in and custom image stamps (with remove.bg background removal)
- Watermarks, headers/footers, Bates numbering
- E-signatures (draw, type, upload)
- Page operations: insert, delete, rotate, merge, split
- PDF security (AES-256 via bundled qpdf.exe)
- Compression and file conversion (Word via pdf2docx, text, images)
- Acrobat Pro-inspired UI with ribbon toolbar

## Requirements

- Flutter 3.x with Windows desktop enabled
- Visual Studio Build Tools with **Desktop development with C++**
- **Windows Developer Mode** enabled (required by pdfrx)
- **Python 3.10+** with pip
- **Tesseract OCR** (required by OCRmyPDF) — [install guide](https://ocrmypdf.readthedocs.io/en/latest/installation.html#installing-tesseract)

## Setup

### 1. Flutter app

```bash
flutter pub get
flutter run -d windows
```

The app auto-starts the Python backend on launch (port **8765**).

### 2. Python OCR backend

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
```

To run the backend manually (optional):

```bash
cd backend
start.bat
```

Or:

```bash
python -m uvicorn main:app --host 127.0.0.1 --port 8765
```

Health check: `http://127.0.0.1:8765/api/health`

### Open workflows

| Action | Description |
|--------|-------------|
| **Open PDF** | Normal annotate/edit; Edit Text uses backend when native text layer is empty |
| **Open with OCR** | Runs OCRmyPDF on open — scanned PDFs become searchable immediately |
| **Make Searchable** (Edit ribbon) | OCR the current document in place |

## Optional: PDF Security (qpdf)

Place `qpdf.exe` in `assets/qpdf/` for encrypt/decrypt features.

## Optional: remove.bg API

Configure your API key in **Settings** for automatic background removal on custom stamps.

## Trademark

**PDF Pro** is a trademark of PDF Pro Software.
