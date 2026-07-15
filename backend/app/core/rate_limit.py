"""
Rate limiting middleware (Section 8 & 9) — caps requests per user per minute
using Redis, so a single abusive client can't drive up your AI API bill or
degrade service for everyone else.
"""
import time

import redis.asyncio as redis
from fastapi import Request
from fastapi.responses import JSONResponse
from starlette.middleware.base import BaseHTTPMiddleware

from app.core.config import settings

_redis_client: redis.Redis | None = None


def get_redis() -> redis.Redis:
    global _redis_client
    if _redis_client is None:
        _redis_client = redis.from_url(settings.REDIS_URL, decode_responses=True)
    return _redis_client


class RateLimitMiddleware(BaseHTTPMiddleware):
    """
    Simple fixed-window rate limiter keyed by client IP (falls back to IP
    since not every request is authenticated, e.g. /api/auth/login itself).
    """

    async def dispatch(self, request: Request, call_next):
        # Skip rate limiting for docs/health so local dev/testing stays smooth.
        if request.url.path in ("/docs", "/openapi.json", "/health"):
            return await call_next(request)

        client_ip = request.client.host if request.client else "unknown"
        window = int(time.time() // 60)
        key = f"ratelimit:{client_ip}:{window}"

        try:
            r = get_redis()
            count = await r.incr(key)
            if count == 1:
                await r.expire(key, 60)

            if count > settings.RATE_LIMIT_PER_MINUTE:
                return JSONResponse(
                    status_code=429,
                    content={"detail": "Too many requests — please slow down and try again shortly."},
                )
        except Exception:
            # If Redis is unreachable, fail open rather than taking the API down.
            pass

        return await call_next(request)
