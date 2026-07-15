"""
Pydantic schemas — define the exact shape of every API request/response.
This is also what auto-generates the OpenAPI docs at /docs.
"""
from datetime import datetime
from typing import Optional, List
from pydantic import BaseModel, EmailStr, Field


# --- Auth ---
class UserCreate(BaseModel):
    email: EmailStr
    password: str = Field(min_length=8)
    display_name: Optional[str] = ""


class UserLogin(BaseModel):
    email: EmailStr
    password: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class UserOut(BaseModel):
    id: str
    email: str
    display_name: str
    theme: str
    language: str
    ai_voice: str
    font_size: str

    class Config:
        from_attributes = True


# --- Chat ---
class ChatRequest(BaseModel):
    conversation_id: Optional[str] = None  # null = start a new conversation
    message: str = Field(min_length=1, max_length=8000)


class MessageOut(BaseModel):
    id: str
    role: str
    content: str
    created_at: datetime

    class Config:
        from_attributes = True


class ConversationOut(BaseModel):
    id: str
    title: str
    created_at: datetime

    class Config:
        from_attributes = True


# --- Settings ---
class SettingsUpdate(BaseModel):
    theme: Optional[str] = None
    language: Optional[str] = None
    ai_voice: Optional[str] = None
    font_size: Optional[str] = None


# --- Memory ---
class MemoryOut(BaseModel):
    id: str
    fact: str
    created_at: datetime

    class Config:
        from_attributes = True


class MemoryCreate(BaseModel):
    fact: str = Field(min_length=1, max_length=500)
