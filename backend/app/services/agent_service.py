"""
AI Agent service (Section 6 & Section 22): lets the LLM autonomously decide
to call tools (web search, weather, reminders, ...) and chain multiple tool
calls before giving a final answer. This uses Anthropic's /v1/messages
tool-use format by default — adjust the payload shape if you point
AI_API_BASE_URL at a different provider.
"""
import json
from typing import List, Dict, Any

import httpx
from sqlalchemy.orm import Session

from app.core.config import settings
from app.services.tools import TOOL_DEFINITIONS, web_search, get_weather, create_reminder

MAX_AGENT_STEPS = 5

AGENT_SYSTEM_PROMPT = """You are JARVIS AI acting as an autonomous agent.
You have tools available: web search, weather, and reminders. Use a tool
whenever the user's request needs current information or an action you
can't complete from conversation context alone. Chain multiple tool calls
if needed, then give a clear, natural final answer. Never fabricate
information a tool could have verified."""


async def run_agent(
    db: Session, user_id: str, history: List[Dict[str, str]]
) -> str:
    messages: List[Dict[str, Any]] = [{"role": m["role"], "content": m["content"]} for m in history]

    headers = {
        "x-api-key": settings.AI_API_KEY,
        "anthropic-version": "2023-06-01",
        "Content-Type": "application/json",
    }

    for _ in range(MAX_AGENT_STEPS):
        payload = {
            "model": settings.AI_MODEL,
            "max_tokens": settings.AI_MAX_TOKENS,
            "system": AGENT_SYSTEM_PROMPT,
            "messages": messages,
            "tools": TOOL_DEFINITIONS,
        }

        async with httpx.AsyncClient(timeout=60.0) as client:
            response = await client.post(
                f"{settings.AI_API_BASE_URL}/messages", json=payload, headers=headers
            )
            response.raise_for_status()
            data = response.json()

        content_blocks = data.get("content", [])
        tool_use_blocks = [b for b in content_blocks if b.get("type") == "tool_use"]

        if not tool_use_blocks:
            # Model gave a final text answer — done.
            text_blocks = [b["text"] for b in content_blocks if b.get("type") == "text"]
            return "\n".join(text_blocks).strip() or "I'm not sure how to answer that."

        # Append the assistant's tool-call turn, then execute each tool.
        messages.append({"role": "assistant", "content": content_blocks})

        tool_results = []
        for block in tool_use_blocks:
            result_text = await _execute_tool(db, user_id, block["name"], block.get("input", {}))
            tool_results.append({
                "type": "tool_result",
                "tool_use_id": block["id"],
                "content": result_text,
            })

        messages.append({"role": "user", "content": tool_results})

    return "I tried a few steps but couldn't finish that — could you rephrase or simplify the request?"


async def _execute_tool(db: Session, user_id: str, name: str, tool_input: dict) -> str:
    try:
        if name == "web_search":
            return await web_search(tool_input["query"])
        if name == "get_weather":
            return await get_weather(tool_input["city"])
        if name == "create_reminder":
            return create_reminder(db, user_id, tool_input["text"], tool_input["remind_at"])
        return f"Unknown tool '{name}'."
    except Exception as e:  # noqa: BLE001 — tool failures shouldn't crash the agent loop
        return f"Tool '{name}' failed: {e}"
