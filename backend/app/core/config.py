"""
Central configuration for JARVIS AI backend.
All values are loaded from environment variables (see .env.example).
Never hardcode secrets here.
"""
import os
from functools import lru_cache


class Settings:
    # --- App ---
    APP_NAME: str = "JARVIS AI"
    ENV: str = os.getenv("ENV", "development")
    DEBUG: bool = os.getenv("DEBUG", "true").lower() == "true"

    # --- Security ---
    SECRET_KEY: str = os.getenv("SECRET_KEY", "CHANGE_ME_IN_PRODUCTION")
    ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = int(os.getenv("ACCESS_TOKEN_EXPIRE_MINUTES", "60"))
    REFRESH_TOKEN_EXPIRE_DAYS: int = int(os.getenv("REFRESH_TOKEN_EXPIRE_DAYS", "30"))

    # --- Database ---
    # Use SQLite for local dev, PostgreSQL for production
    # e.g. postgresql+psycopg2://user:pass@host:5432/jarvis
    DATABASE_URL: str = os.getenv("DATABASE_URL", "sqlite:///./jarvis.db")

    # --- Redis (rate limiting / caching / sessions) ---
    REDIS_URL: str = os.getenv("REDIS_URL", "redis://localhost:6379/0")

    # --- AI Provider ---
    # Works with any OpenAI-compatible or Anthropic-compatible endpoint.
    AI_API_KEY: str = os.getenv("AI_API_KEY", "")
    AI_API_BASE_URL: str = os.getenv("AI_API_BASE_URL", "https://api.anthropic.com/v1")
    AI_MODEL: str = os.getenv("AI_MODEL", "claude-sonnet-5")
    AI_MAX_TOKENS: int = int(os.getenv("AI_MAX_TOKENS", "1024"))

    # --- Tools (Phase 6: AI Agent) ---
    SEARCH_API_KEY: str = os.getenv("SEARCH_API_KEY", "")
    SEARCH_API_URL: str = os.getenv("SEARCH_API_URL", "https://api.search.brave.com/res/v1/web/search")
    WEATHER_API_URL: str = os.getenv("WEATHER_API_URL", "https://api.open-meteo.com/v1/forecast")

    # --- CORS ---
    ALLOWED_ORIGINS: list = os.getenv("ALLOWED_ORIGINS", "*").split(",")

    # --- Rate limiting ---
    RATE_LIMIT_PER_MINUTE: int = int(os.getenv("RATE_LIMIT_PER_MINUTE", "30"))


@lru_cache()
def get_settings() -> Settings:
    return Settings()


settings = get_settings()
