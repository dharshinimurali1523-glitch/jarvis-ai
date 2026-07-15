"""
Agent endpoint (Section 6 & 22): a tool-enabled chat call. Unlike the
streaming /api/chat endpoint, this returns one final answer, since tool-use
loops need to complete before there's a coherent reply to show.
"""
from datetime import datetime
from typing import List

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.db.models import Conversation, Message, Reminder
from app.schemas.schemas import ChatRequest
from app.core.security import get_current_user_id
from app.services.agent_service import run_agent

router = APIRouter(prefix="/api/agent", tags=["agent"])


@router.post("/chat")
async def agent_chat(
    payload: ChatRequest,
    user_id: str = Depends(get_current_user_id),
    db: Session = Depends(get_db),
):
    if payload.conversation_id:
        conversation = (
            db.query(Conversation)
            .filter(Conversation.id == payload.conversation_id, Conversation.user_id == user_id)
            .first()
        )
        if not conversation:
            raise HTTPException(status_code=404, detail="Conversation not found")
    else:
        conversation = Conversation(user_id=user_id, title=payload.message[:40] or "New chat")
        db.add(conversation)
        db.commit()
        db.refresh(conversation)

    user_msg = Message(conversation_id=conversation.id, role="user", content=payload.message)
    db.add(user_msg)
    db.commit()

    recent = (
        db.query(Message)
        .filter(Message.conversation_id == conversation.id)
        .order_by(Message.created_at.asc())
        .limit(20)
        .all()
    )
    history = [{"role": m.role, "content": m.content} for m in recent]

    reply = await run_agent(db, user_id, history)

    assistant_msg = Message(conversation_id=conversation.id, role="assistant", content=reply)
    db.add(assistant_msg)
    db.commit()

    return {"reply": reply, "conversation_id": conversation.id}


@router.get("/reminders")
def list_reminders(user_id: str = Depends(get_current_user_id), db: Session = Depends(get_db)):
    reminders = (
        db.query(Reminder)
        .filter(Reminder.user_id == user_id, Reminder.completed == False)  # noqa: E712
        .order_by(Reminder.remind_at.asc())
        .all()
    )
    return [
        {"id": r.id, "text": r.text, "remind_at": r.remind_at.isoformat(), "completed": r.completed}
        for r in reminders
    ]


@router.delete("/reminders/{reminder_id}", status_code=204)
def delete_reminder(
    reminder_id: str, user_id: str = Depends(get_current_user_id), db: Session = Depends(get_db)
):
    reminder = db.query(Reminder).filter(Reminder.id == reminder_id, Reminder.user_id == user_id).first()
    if not reminder:
        raise HTTPException(status_code=404, detail="Reminder not found")
    db.delete(reminder)
    db.commit()
