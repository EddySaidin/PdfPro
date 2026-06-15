"""PDF processing via PyMuPDF and OCRmyPDF."""

from __future__ import annotations

import io
import tempfile
from pathlib import Path
from typing import Any

import fitz  # PyMuPDF
import ocrmypdf
from pdf2docx import Converter


def make_searchable(pdf_bytes: bytes, language: str = "eng") -> bytes:
    """Add a searchable text layer to scanned/image PDFs (Acrobat-style OCR)."""
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "input.pdf"
        dst = Path(tmp) / "output.pdf"
        src.write_bytes(pdf_bytes)

        ocrmypdf.ocr(
            src,
            dst,
            language=language,
            deskew=True,
            rotate_pages=True,
            optimize=1,
            progress_bar=False,
        )
        return dst.read_bytes()


def extract_text_blocks(pdf_bytes: bytes, page_index: int) -> list[dict[str, Any]]:
    """Return text spans with bounding boxes in PDF page coordinates."""
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    try:
        if page_index < 0 or page_index >= doc.page_count:
            return []
        page = doc[page_index]
        page_height = page.rect.height
        blocks_out: list[dict[str, Any]] = []

        data = page.get_text("dict")
        for block in data.get("blocks", []):
            if block.get("type") != 0:
                continue
            for line in block.get("lines", []):
                for span in line.get("spans", []):
                    text = (span.get("text") or "").strip()
                    if not text:
                        continue
                    x0, y0, x1, y1 = span["bbox"]
                    # Convert PDF (bottom-left) to top-left Flutter-style coords.
                    blocks_out.append(
                        {
                            "text": text,
                            "bounds": {
                                "left": x0,
                                "top": y0,
                                "right": x1,
                                "bottom": y1,
                            },
                            "fontSize": float(span.get("size", 12)),
                            "pageWidth": float(page.rect.width),
                            "pageHeight": page_height,
                        }
                    )
        return blocks_out
    finally:
        doc.close()


def find_text_at_point(
    pdf_bytes: bytes, page_index: int, x: float, y: float, margin: float = 4.0
) -> dict[str, Any] | None:
    """Hit-test a word at a page-local point (top-left origin)."""
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    try:
        if page_index < 0 or page_index >= doc.page_count:
            return None
        page = doc[page_index]
        page_height = page.rect.height
        hits: list[tuple[float, dict[str, Any]]] = []

        for word in page.get_text("words"):
            x0, y0, x1, y1, text, *_ = word
            if not str(text).strip():
                continue
            bounds = {"left": x0, "top": y0, "right": x1, "bottom": y1}
            if not _contains(bounds, x, y, margin):
                continue
            area = (x1 - x0) * (y1 - y0)
            hits.append(
                (
                    area,
                    {
                        "text": str(text),
                        "bounds": bounds,
                        "fontSize": float((y1 - y0) * 0.85),
                        "pageWidth": float(page.rect.width),
                        "pageHeight": page_height,
                    },
                )
            )

        if not hits:
            return None
        hits.sort(key=lambda h: h[0])
        return hits[0][1]
    finally:
        doc.close()


def find_text_occurrences(
    pdf_bytes: bytes, search_text: str, page_indices: list[int] | None = None
) -> list[dict[str, Any]]:
    """Find all occurrences of search_text with bounds (PyMuPDF search_for)."""
    needle = search_text.strip()
    if not needle:
        return []

    results: list[dict[str, Any]] = []
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    try:
        indices = page_indices or list(range(doc.page_count))
        for page_index in indices:
            if page_index < 0 or page_index >= doc.page_count:
                continue
            page = doc[page_index]
            for rect in page.search_for(needle):
                results.append(
                    {
                        "pageIndex": page_index,
                        "text": needle,
                        "bounds": {
                            "left": float(rect.x0),
                            "top": float(rect.y0),
                            "right": float(rect.x1),
                            "bottom": float(rect.y1),
                        },
                        "fontSize": float(rect.height * 0.85),
                        "pageWidth": float(page.rect.width),
                        "pageHeight": float(page.rect.height),
                    }
                )
    finally:
        doc.close()
    return results


def replace_text_region(
    pdf_bytes: bytes,
    page_index: int,
    bounds: dict[str, float],
    new_text: str,
    font_size: float = 12.0,
) -> bytes:
    """White-out a region and insert replacement text (visual edit)."""
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    try:
        page = doc[page_index]
        rect = fitz.Rect(
            bounds["left"],
            bounds["top"],
            bounds["right"],
            bounds["bottom"],
        )
        # Cover existing content.
        page.add_redact_annot(rect, fill=(1, 1, 1))
        page.apply_redactions()
        # Insert new text at top-left of region.
        page.insert_text(
            fitz.Point(bounds["left"], bounds["top"] + font_size * 0.85),
            new_text,
            fontsize=font_size,
            color=(0, 0, 0),
        )
        return doc.tobytes()
    finally:
        doc.close()


def pdf_to_docx(pdf_bytes: bytes) -> bytes:
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / "input.pdf"
        dst = Path(tmp) / "output.docx"
        src.write_bytes(pdf_bytes)
        cv = Converter(str(src))
        try:
            cv.convert(str(dst))
        finally:
            cv.close()
        return dst.read_bytes()


def page_count(pdf_bytes: bytes) -> int:
    doc = fitz.open(stream=pdf_bytes, filetype="pdf")
    try:
        return doc.page_count
    finally:
        doc.close()


def _contains(bounds: dict[str, float], x: float, y: float, margin: float) -> bool:
    return (
        bounds["left"] - margin <= x <= bounds["right"] + margin
        and bounds["top"] - margin <= y <= bounds["bottom"] + margin
    )
