"""
JARVIS AI backend entrypoint.

Run locally:
    uvicorn app.main:app --reload --port 8000

Docs available at http://localhost:8000/docs
"""
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.core.rate_limit import RateLimitMiddleware
from app.db.database import Base, engine
from app.api.routes import auth, chat, settings as settings_routes, images, files, agent

# Create tables on startup (fine for dev/SQLite; use Alembic migrations in production)
Base.metadata.create_all(bind=engine)

app = FastAPI(
    title=settings.APP_NAME,
    description="Backend API for the JARVIS AI assistant.",
    version="1.0.0",
)

app.add_middleware(RateLimitMiddleware)
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.ALLOWED_ORIGINS,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(chat.router)
app.include_router(settings_routes.router)
app.include_router(images.router)
app.include_router(files.router)
app.include_router(agent.router)


@app.get("/health")
def health_check():
    return {"status": "ok", "app": settings.APP_NAME, "env": settings.ENV}
