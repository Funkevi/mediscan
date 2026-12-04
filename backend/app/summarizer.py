"""Plain-language summaries of lab results.

Uses a small local LLM served by Ollama (default model: qwen2.5:1.5b) when
OLLAMA_URL is set, and falls back to a deterministic rule-based summary when
the model is not configured or does not answer in time.
"""

import logging
import os

import httpx

from .schemas import ResultIn

log = logging.getLogger("mediscan.summarizer")

OLLAMA_URL = os.getenv("OLLAMA_URL", "").rstrip("/")
OLLAMA_MODEL = os.getenv("OLLAMA_MODEL", "qwen2.5:1.5b")
LLM_TIMEOUT = float(os.getenv("LLM_TIMEOUT", "60"))

SYSTEM_PROMPT = (
    "You explain blood test results to a patient in simple, calm, plain English. "
    "Use short sentences and no jargon. Mention each value that is high or low, what it usually "
    "means and one practical next step. Do not diagnose and do not suggest medicine doses. "
    "Finish by recommending they discuss the results with their doctor. Keep it under 150 words."
)


def _fmt(v: float | None) -> str:
    if v is None:
        return "?"
    return f"{v:g}"


def _describe(r: ResultIn) -> str:
    if r.low is not None and r.high is not None:
        rng = f"{_fmt(r.low)}-{_fmt(r.high)}"
    elif r.high is not None:
        rng = f"below {_fmt(r.high)}"
    elif r.low is not None:
        rng = f"above {_fmt(r.low)}"
    else:
        rng = "not given"
    return f"- {r.name}: {_fmt(r.value)} {r.unit} (usual range {rng}) -> {r.status.upper()}"


def build_prompt(results: list[ResultIn]) -> str:
    lines = "\n".join(_describe(r) for r in results)
    return f"Here are my lab results:\n{lines}\n\nPlease explain them to me."


def rule_summary(results: list[ResultIn]) -> str:
    if not results:
        return "No test values were provided."
    abnormal = [r for r in results if r.status != "normal"]
    if not abnormal:
        return (
            f"All {len(results)} values are within their usual ranges. "
            "Keep up your current habits and repeat tests as your doctor advises."
        )
    parts = [f"{r.name} is {r.status} ({_fmt(r.value)} {r.unit})" for r in abnormal]
    return (
        f"{len(abnormal)} of {len(results)} values are outside the usual range: "
        + "; ".join(parts)
        + ". One result on its own is rarely a diagnosis. Please go through these with your doctor, "
        "who can compare them with your symptoms and history."
    )


async def summarize(results: list[ResultIn]) -> tuple[str, str]:
    if OLLAMA_URL and results:
        try:
            async with httpx.AsyncClient(timeout=LLM_TIMEOUT) as client:
                resp = await client.post(
                    f"{OLLAMA_URL}/api/chat",
                    json={
                        "model": OLLAMA_MODEL,
                        "stream": False,
                        "options": {"temperature": 0.2},
                        "messages": [
                            {"role": "system", "content": SYSTEM_PROMPT},
                            {"role": "user", "content": build_prompt(results)},
                        ],
                    },
                )
                resp.raise_for_status()
                text = resp.json()["message"]["content"].strip()
                if text:
                    return text, "llm"
        except Exception as exc:  # network, timeout, model not pulled ...
            log.warning("LLM summary failed, using rules: %s", exc)
    return rule_summary(results), "rules"
