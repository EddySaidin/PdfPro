"""PdfPro Python backend — OCR and PDF text operations."""

from __future__ import annotations

import io

from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.responses import Response

from services.pdf_engine import (
    extract_text_blocks,
    find_text_at_point,
    find_text_occurrences,
    make_searchable,
    page_count,
    pdf_to_docx,
    replace_text_region,
)

app = FastAPI(title="PdfPro Backend", version="1.0.0")


@app.get("/api/health")
def health():
    return {"status": "ok", "engine": "pymupdf+ocrmypdf"}


@app.post("/api/pdf/make-searchable")
async def api_make_searchable(
    file: UploadFile = File(...),
    language: str = Form("eng"),
):
    """OCR scanned PDFs — adds hidden text layer (Acrobat 'Recognize Text')."""
    try:
        pdf_bytes = await file.read()
        result = make_searchable(pdf_bytes, language=language)
        return Response(
            content=result,
            media_type="application/pdf",
            headers={"Content-Disposition": "attachment; filename=searchable.pdf"},
        )
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post("/api/pdf/text-blocks")
async def api_text_blocks(
    file: UploadFile = File(...),
    page_index: int = Form(0),
):
    try:
        pdf_bytes = await file.read()
        blocks = extract_text_blocks(pdf_bytes, page_index)
        return {"pageIndex": page_index, "blocks": blocks, "count": len(blocks)}
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post("/api/pdf/text-at-point")
async def api_text_at_point(
    file: UploadFile = File(...),
    page_index: int = Form(0),
    x: float = Form(...),
    y: float = Form(...),
):
    try:
        pdf_bytes = await file.read()
        hit = find_text_at_point(pdf_bytes, page_index, x, y)
        return {"hit": hit}
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post("/api/pdf/find-occurrences")
async def api_find_occurrences(
    file: UploadFile = File(...),
    search_text: str = Form(...),
    page_indices: str = Form(""),
):
    try:
        pdf_bytes = await file.read()
        indices = (
            [int(p) for p in page_indices.split(",") if p.strip().isdigit()]
            if page_indices.strip()
            else None
        )
        hits = find_text_occurrences(pdf_bytes, search_text, indices)
        return {"occurrences": hits, "count": len(hits)}
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post("/api/pdf/replace-text")
async def api_replace_text(
    file: UploadFile = File(...),
    page_index: int = Form(0),
    left: float = Form(...),
    top: float = Form(...),
    right: float = Form(...),
    bottom: float = Form(...),
    new_text: str = Form(...),
    font_size: float = Form(12.0),
):
    try:
        pdf_bytes = await file.read()
        bounds = {"left": left, "top": top, "right": right, "bottom": bottom}
        result = replace_text_region(
            pdf_bytes, page_index, bounds, new_text, font_size=font_size
        )
        return Response(content=result, media_type="application/pdf")
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post("/api/pdf/to-docx")
async def api_to_docx(file: UploadFile = File(...)):
    try:
        pdf_bytes = await file.read()
        docx_bytes = pdf_to_docx(pdf_bytes)
        return Response(
            content=docx_bytes,
            media_type="application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        )
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc


@app.post("/api/pdf/page-count")
async def api_page_count(file: UploadFile = File(...)):
    try:
        pdf_bytes = await file.read()
        return {"pageCount": page_count(pdf_bytes)}
    except Exception as exc:
        raise HTTPException(status_code=500, detail=str(exc)) from exc
