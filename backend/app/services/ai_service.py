"""
AI service layer — the ONLY place in the backend that talks to the LLM provider.
Keeping this isolated means swapping providers (OpenAI <-> Anthropic <-> local)
later only touches this one file.

Uses an OpenAI-compatible /chat/completions style streaming call. Adjust
`AI_API_BASE_URL` / `AI_MODEL` in .env to point at your provider of choice.
"""
import json
from typing import AsyncGenerator, List, Dict

import httpx

from app.core.config import settings

SYSTEM_PROMPT = """You are JARVIS AI — a premium, futuristic personal assistant.
Always remain friendly, calm, and respectful. If asked about other AI systems,
give a factual, balanced comparison; never insult or disparage them.
Never fabricate information — if you don't know something, say so clearly or
note that a web search would be needed. Maintain conversation context, ask a
clarifying question when a request is ambiguous, and respond naturally in
whichever language the user is using (English, Tamil, Hindi, Malayalam, or
Tanglish), switching languages seamlessly if the user does."""


def build_messages(history: List[Dict[str, str]], memories: List[str]) -> List[Dict[str, str]]:
    """Combine system prompt + long-term memory facts + recent chat history."""
    system_content = SYSTEM_PROMPT
    if memories:
        facts = "\n".join(f"- {m}" for m in memories)
        system_content += f"\n\nThings you remember about this user (only use if relevant):\n{facts}"

    return [{"role": "system", "content": system_content}, *history]


async def stream_chat_completion(
    history: List[Dict[str, str]], memories: List[str]
) -> AsyncGenerator[str, None]:
    """
    Calls the LLM provider in streaming mode and yields text chunks as they
    arrive, so the FastAPI endpoint can forward them to the client immediately.
    """
    messages = build_messages(history, memories)

    payload = {
        "model": settings.AI_MODEL,
        "messages": messages,
        "max_tokens": settings.AI_MAX_TOKENS,
        "stream": True,
    }
    headers = {
        "Authorization": f"Bearer {settings.AI_API_KEY}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=60.0) as client:
        async with client.stream(
            "POST", f"{settings.AI_API_BASE_URL}/chat/completions", json=payload, headers=headers
        ) as response:
            response.raise_for_status()
            async for line in response.aiter_lines():
                if not line or not line.startswith("data:"):
                    continue
                data = line.removeprefix("data:").strip()
                if data == "[DONE]":
                    break
                try:
                    chunk = json.loads(data)
                    delta = chunk["choices"][0]["delta"].get("content", "")
                    if delta:
                        yield delta
                except (KeyError, json.JSONDecodeError):
                    continue


async def describe_image(image_b64: str, media_type: str, question: str) -> str:
    """
    Sends an image + question to a multimodal (vision-capable) model and
    returns a plain-text answer (Section 5 — image understanding).
    """
    payload = {
        "model": settings.AI_MODEL,
        "max_tokens": settings.AI_MAX_TOKENS,
        "messages": [
            {
                "role": "user",
                "content": [
                    {"type": "text", "text": question},
                    {
                        "type": "image_url",
                        "image_url": {"url": f"data:{media_type};base64,{image_b64}"},
                    },
                ],
            }
        ],
    }
    headers = {
        "Authorization": f"Bearer {settings.AI_API_KEY}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=60.0) as client:
        response = await client.post(
            f"{settings.AI_API_BASE_URL}/chat/completions", json=payload, headers=headers
        )
        response.raise_for_status()
        data = response.json()
        return data["choices"][0]["message"]["content"]


async def generate_image(prompt: str) -> str:
    """
    Calls an image-generation endpoint and returns either a URL or base64
    string depending on the provider's response shape (Section 5 — image
    generation). Point AI_API_BASE_URL at a provider that exposes
    /images/generations (OpenAI-compatible) for this to work out of the box.
    """
    payload = {"prompt": prompt, "n": 1, "size": "1024x1024"}
    headers = {
        "Authorization": f"Bearer {settings.AI_API_KEY}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=90.0) as client:
        response = await client.post(
            f"{settings.AI_API_BASE_URL}/images/generations", json=payload, headers=headers
        )
        response.raise_for_status()
        data = response.json()
        item = data["data"][0]
        return item.get("url") or item.get("b64_json", "")


async def run_text_task(instruction: str, content: str) -> str:
    """
    One-off, non-streamed text task — used for document summarization,
    translation, grammar correction, and email drafting (Section 5).
    Kept separate from the chat pipeline since these aren't conversational.
    """
    payload = {
        "model": settings.AI_MODEL,
        "max_tokens": settings.AI_MAX_TOKENS,
        "messages": [
            {"role": "system", "content": "You are JARVIS AI, a precise and helpful writing/document assistant."},
            {"role": "user", "content": f"{instruction}\n\n---\n{content}\n---"},
        ],
    }
    headers = {
        "Authorization": f"Bearer {settings.AI_API_KEY}",
        "Content-Type": "application/json",
    }

    async with httpx.AsyncClient(timeout=90.0) as client:
        response = await client.post(
            f"{settings.AI_API_BASE_URL}/chat/completions", json=payload, headers=headers
        )
        response.raise_for_status()
        data = response.json()
        return data["choices"][0]["message"]["content"]
