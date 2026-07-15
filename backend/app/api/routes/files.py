"""
File AI endpoints (Section 5): upload a document (PDF/txt/md/csv) and run a
task against it — summarize, translate, grammar-correct, or extract key
points. Also covers plain "email writing" as a text-only task with no file.
"""
from fastapi import APIRouter, Depends, UploadFile, File, Form, HTTPException

from app.core.security import get_current_user_id
from app.services.file_service import extract_text
from app.services.ai_service import run_text_task

router = APIRouter(prefix="/api/files", tags=["files"])

MAX_FILE_BYTES = 15 * 1024 * 1024  # 15 MB

TASK_INSTRUCTIONS = {
    "summarize": "Summarize the following document in clear, concise bullet points.",
    "key_points": "Extract the 5-8 most important key points from this document.",
    "grammar": "Correct grammar and spelling in the following text. Return only the corrected text.",
    "translate_ta": "Translate the following text into Tamil, keeping the tone natural.",
    "translate_hi": "Translate the following text into Hindi, keeping the tone natural.",
    "translate_ml": "Translate the following text into Malayalam, keeping the tone natural.",
    "translate_en": "Translate the following text into English, keeping the tone natural.",
}


@router.post("/analyze")
async def analyze_file(
    file: UploadFile = File(...),
    task: str = Form("summarize"),
    user_id: str = Depends(get_current_user_id),
):
    if task not in TASK_INSTRUCTIONS:
        raise HTTPException(status_code=422, detail=f"Unknown task '{task}'")

    contents = await file.read()
    if len(contents) > MAX_FILE_BYTES:
        raise HTTPException(status_code=413, detail="File too large (max 15MB)")

    try:
        text = extract_text(file.filename or "upload", contents)
    except ValueError as e:
        raise HTTPException(status_code=422, detail=str(e))

    if not text.strip():
        raise HTTPException(status_code=422, detail="Couldn't extract any readable text from this file")

    result = await run_text_task(TASK_INSTRUCTIONS[task], text)
    return {"result": result, "task": task, "filename": file.filename}


@router.post("/email")
async def write_email(
    purpose: str = Form(...),
    recipient_context: str = Form(""),
    tone: str = Form("professional"),
    user_id: str = Depends(get_current_user_id),
):
    """Email writing helper (Section 5) — no file needed."""
    instruction = (
        f"Write a {tone} email. Purpose: {purpose}. "
        f"Recipient context: {recipient_context or 'none provided'}. "
        "Include a subject line."
    )
    result = await run_text_task(instruction, "")
    return {"result": result}
