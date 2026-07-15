"""
Memory & context helpers (Section 18 + Section 3 context management).

- detect_memory_candidate(): lightweight heuristic that flags messages worth
  asking the user "should I remember this?" about. Kept simple and
  explainable on purpose — a full implementation would let the LLM itself
  flag this via function calling (see agent_service.py in Phase 6).
- summarize_older_messages(): collapses old messages into a short summary
  so long conversations don't blow the model's context window.
"""
from typing import List, Dict, Optional

MEMORY_TRIGGER_PHRASES = [
    "remember that", "remember i", "remember my", "don't forget",
    "please remember", "keep in mind", "note that i",
]


def detect_memory_candidate(user_message: str) -> Optional[str]:
    """Returns a cleaned-up candidate fact string if the message looks like
    something the user wants remembered, else None."""
    lowered = user_message.lower()
    for phrase in MEMORY_TRIGGER_PHRASES:
        if phrase in lowered:
            idx = lowered.index(phrase)
            candidate = user_message[idx:].strip()
            return candidate[:500]
    return None


async def summarize_older_messages(messages: List[Dict[str, str]]) -> str:
    """
    Summarizes a batch of older messages into a compact paragraph.
    Uses the same AI service as chat, but with a one-off, non-streaming call.
    """
    from app.services.ai_service import stream_chat_completion

    transcript = "\n".join(f"{m['role']}: {m['content']}" for m in messages)
    prompt = [
        {
            "role": "user",
            "content": (
                "Summarize the following conversation in 2-3 sentences, "
                "keeping only facts and decisions that matter for future "
                f"context:\n\n{transcript}"
            ),
        }
    ]

    summary = ""
    async for chunk in stream_chat_completion(prompt, memories=[]):
        summary += chunk
    return summary.strip()
