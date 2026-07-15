"""
Concrete tool implementations the AI agent can call (Section 6: function
calling / tool use). Each tool is a plain async function; agent_service.py
maps LLM tool-call requests to these by name.
"""
from datetime import datetime

import httpx
from sqlalchemy.orm import Session

from app.core.config import settings
from app.db.models import Reminder


async def web_search(query: str) -> str:
    """Search the web for current information (Section 16 — external knowledge).
    Only used when the answer isn't in conversation history or training data."""
    if not settings.SEARCH_API_KEY:
        return "Web search is not configured (missing SEARCH_API_KEY)."

    headers = {"X-Subscription-Token": settings.SEARCH_API_KEY, "Accept": "application/json"}
    params = {"q": query, "count": 5}

    async with httpx.AsyncClient(timeout=15.0) as client:
        response = await client.get(settings.SEARCH_API_URL, headers=headers, params=params)
        response.raise_for_status()
        data = response.json()

    results = data.get("web", {}).get("results", [])[:5]
    if not results:
        return "No results found."

    lines = [f"- {r.get('title')}: {r.get('description', '')} ({r.get('url')})" for r in results]
    return "\n".join(lines)


async def get_weather(city: str) -> str:
    """Get current weather for a city (Section 5 — calendar/reminder style
    utility tool). Uses Open-Meteo's free geocoding + forecast APIs."""
    async with httpx.AsyncClient(timeout=15.0) as client:
        geo = await client.get(
            "https://geocoding-api.open-meteo.com/v1/search", params={"name": city, "count": 1}
        )
        geo.raise_for_status()
        results = geo.json().get("results")
        if not results:
            return f"Couldn't find a location named '{city}'."

        lat, lon = results[0]["latitude"], results[0]["longitude"]
        forecast = await client.get(
            settings.WEATHER_API_URL,
            params={"latitude": lat, "longitude": lon, "current_weather": True},
        )
        forecast.raise_for_status()
        current = forecast.json().get("current_weather", {})

    return (
        f"Current weather in {city}: {current.get('temperature')}°C, "
        f"wind {current.get('windspeed')} km/h."
    )


def create_reminder(db: Session, user_id: str, text: str, remind_at_iso: str) -> str:
    """Creates a reminder row (Section 5). Actual push-notification delivery
    is a background job — see Phase 7 for the scheduler setup."""
    try:
        remind_at = datetime.fromisoformat(remind_at_iso)
    except ValueError:
        return "I couldn't understand that date/time — please use ISO format (YYYY-MM-DDTHH:MM)."

    reminder = Reminder(user_id=user_id, text=text, remind_at=remind_at)
    db.add(reminder)
    db.commit()
    return f"Reminder set: \"{text}\" at {remind_at.isoformat()}."


TOOL_DEFINITIONS = [
    {
        "name": "web_search",
        "description": "Search the web for current, up-to-date, or factual information not in the conversation.",
        "input_schema": {
            "type": "object",
            "properties": {"query": {"type": "string", "description": "The search query"}},
            "required": ["query"],
        },
    },
    {
        "name": "get_weather",
        "description": "Get the current weather for a given city.",
        "input_schema": {
            "type": "object",
            "properties": {"city": {"type": "string"}},
            "required": ["city"],
        },
    },
    {
        "name": "create_reminder",
        "description": "Create a reminder for the user at a specific date/time.",
        "input_schema": {
            "type": "object",
            "properties": {
                "text": {"type": "string", "description": "What to remind the user about"},
                "remind_at": {"type": "string", "description": "ISO 8601 datetime, e.g. 2026-07-14T09:00:00"},
            },
            "required": ["text", "remind_at"],
        },
    },
]
