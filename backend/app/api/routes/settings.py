"""
Settings (Section 19) and Memory (Section 18) endpoints.
"""
from typing import List

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.db.database import get_db
from app.db.models import User, Memory
from app.schemas.schemas import SettingsUpdate, UserOut, MemoryOut, MemoryCreate
from app.core.security import get_current_user_id

router = APIRouter(prefix="/api", tags=["settings"])


@router.patch("/settings", response_model=UserOut)
def update_settings(
    payload: SettingsUpdate,
    user_id: str = Depends(get_current_user_id),
    db: Session = Depends(get_db),
):
    user = db.query(User).filter(User.id == user_id).first()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(user, field, value)

    db.commit()
    db.refresh(user)
    return user


@router.get("/memories", response_model=List[MemoryOut])
def list_memories(user_id: str = Depends(get_current_user_id), db: Session = Depends(get_db)):
    return db.query(Memory).filter(Memory.user_id == user_id).all()


@router.post("/memories", response_model=MemoryOut, status_code=201)
def add_memory(
    payload: MemoryCreate, user_id: str = Depends(get_current_user_id), db: Session = Depends(get_db)
):
    """Only ever called after the user has explicitly agreed to remember something."""
    memory = Memory(user_id=user_id, fact=payload.fact)
    db.add(memory)
    db.commit()
    db.refresh(memory)
    return memory


@router.delete("/memories/{memory_id}", status_code=204)
def delete_memory(
    memory_id: str, user_id: str = Depends(get_current_user_id), db: Session = Depends(get_db)
):
    memory = db.query(Memory).filter(Memory.id == memory_id, Memory.user_id == user_id).first()
    if not memory:
        raise HTTPException(status_code=404, detail="Memory not found")
    db.delete(memory)
    db.commit()
