"""
Image AI endpoints (Section 5): image understanding (vision) and image
generation. Kept as thin wrappers around ai_service so provider-specific
details stay in one place.
"""
import base64

from fastapi import APIRouter, Depends, UploadFile, File, Form, HTTPException
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.core.security import get_current_user_id
from app.services.ai_service import describe_image, generate_image

router = APIRouter(prefix="/api/images", tags=["images"])

MAX_IMAGE_BYTES = 8 * 1024 * 1024  # 8 MB upload cap


@router.post("/understand")
async def understand_image(
    file: UploadFile = File(...),
    question: str = Form("What's in this image?"),
    user_id: str = Depends(get_current_user_id),
):
    contents = await file.read()
    if len(contents) > MAX_IMAGE_BYTES:
        raise HTTPException(status_code=413, detail="Image too large (max 8MB)")

    b64 = base64.b64encode(contents).decode()
    media_type = file.content_type or "image/jpeg"

    answer = await describe_image(image_b64=b64, media_type=media_type, question=question)
    return {"answer": answer}


@router.post("/generate")
async def generate(
    prompt: str = Form(...),
    user_id: str = Depends(get_current_user_id),
):
    if not prompt.strip():
        raise HTTPException(status_code=422, detail="Prompt cannot be empty")

    image_url_or_b64 = await generate_image(prompt=prompt)
    return {"image": image_url_or_b64}
