"""
Chat endpoints — this is the heart of JARVIS AI's text pipeline (Section 3).

Flow per request:
  1. Authenticate user (JWT)
  2. Load/create conversation
  3. Save the user's new message
  4. Build prompt = system prompt + memories + recent history
  5. Stream the LLM response back to the client token-by-token
  6. Save the final assistant message once streaming completes
"""
from typing import List

from fastapi import APIRouter, Depends, HTTPException
from fastapi.responses import StreamingResponse
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.db.models import Conversation, Message, Memory
from app.schemas.schemas import ChatRequest, ConversationOut, MessageOut
from app.core.security import get_current_user_id
from app.services.ai_service import stream_chat_completion
from app.services.memory_service import detect_memory_candidate, summarize_older_messages

router = APIRouter(prefix="/api/chat", tags=["chat"])

MAX_HISTORY_MESSAGES = 20   # simple context-window control (Section 3)
SUMMARIZE_THRESHOLD = 40    # once a conversation exceeds this many messages,
                            # older ones get collapsed into a summary instead
                            # of being sent in full every time


@router.post("")
async def send_message(
    payload: ChatRequest,
    user_id: str = Depends(get_current_user_id),
    db: Session = Depends(get_db),
):
    # 1. Load or create the conversation
    if payload.conversation_id:
        conversation = (
            db.query(Conversation)
            .filter(Conversation.id == payload.conversation_id, Conversation.user_id == user_id)
            .first()
        )
        if not conversation:
            raise HTTPException(status_code=404, detail="Conversation not found")
    else:
        conversation = Conversation(
            user_id=user_id, title=payload.message[:40] or "New chat"
        )
        db.add(conversation)
        db.commit()
        db.refresh(conversation)

    # 2. Save user message
    user_msg = Message(conversation_id=conversation.id, role="user", content=payload.message)
    db.add(user_msg)
    db.commit()

    # 3. Build recent history (short-term memory, Section 3)
    all_messages = (
        db.query(Message)
        .filter(Message.conversation_id == conversation.id)
        .order_by(Message.created_at.asc())
        .all()
    )

    if len(all_messages) > SUMMARIZE_THRESHOLD:
        older = all_messages[: -MAX_HISTORY_MESSAGES]
        recent = all_messages[-MAX_HISTORY_MESSAGES:]
        summary_text = await summarize_older_messages(
            [{"role": m.role, "content": m.content} for m in older]
        )
        history = [
            {"role": "system", "content": f"Earlier conversation summary: {summary_text}"},
            *[{"role": m.role, "content": m.content} for m in recent],
        ]
    else:
        history = [{"role": m.role, "content": m.content} for m in all_messages[-MAX_HISTORY_MESSAGES:]]

    # 4. Long-term memory facts (Section 18)
    memories: List[str] = [
        m.fact for m in db.query(Memory).filter(Memory.user_id == user_id).all()
    ]

    # 4b. Detect if this message contains something worth remembering.
    # We never save automatically — the frontend surfaces this via the
    # X-Memory-Candidate header and shows a consent dialog (Section 18).
    memory_candidate = detect_memory_candidate(payload.message)

    # 5. Stream the response, saving the full text once done
    async def event_stream():
        full_reply = ""
        async for chunk in stream_chat_completion(history, memories):
            full_reply += chunk
            yield chunk

        assistant_msg = Message(
            conversation_id=conversation.id, role="assistant", content=full_reply
        )
        db.add(assistant_msg)
        db.commit()

    headers = {"X-Conversation-Id": conversation.id}
    if memory_candidate:
        # Headers must be ASCII/latin-1 safe; keep it short and URL-encode-free.
        headers["X-Memory-Candidate"] = memory_candidate.encode("ascii", "ignore").decode()

    return StreamingResponse(event_stream(), media_type="text/plain", headers=headers)


@router.get("/conversations", response_model=List[ConversationOut])
def list_conversations(user_id: str = Depends(get_current_user_id), db: Session = Depends(get_db)):
    return (
        db.query(Conversation)
        .filter(Conversation.user_id == user_id)
        .order_by(Conversation.created_at.desc())
        .all()
    )


@router.get("/conversations/{conversation_id}/messages", response_model=List[MessageOut])
def get_messages(
    conversation_id: str,
    user_id: str = Depends(get_current_user_id),
    db: Session = Depends(get_db),
):
    conversation = (
        db.query(Conversation)
        .filter(Conversation.id == conversation_id, Conversation.user_id == user_id)
        .first()
    )
    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")

    return (
        db.query(Message)
        .filter(Message.conversation_id == conversation_id)
        .order_by(Message.created_at.asc())
        .all()
    )
