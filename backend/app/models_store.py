"""Where optional imaging models live, and fetching them on first use."""

from __future__ import annotations

import os
import threading
from pathlib import Path

import httpx

MODEL_DIR = Path(os.getenv("MEDISCAN_MODEL_DIR") or Path.home() / ".mediscan" / "models")
_lock = threading.Lock()


def fetch(filename: str, url: str, min_bytes: int = 1_000_000) -> Path:
    """Return the local path of a model file, downloading it once if missing."""
    path = MODEL_DIR / filename
    with _lock:
        if path.exists() and path.stat().st_size >= min_bytes:
            return path
        MODEL_DIR.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(path.suffix + ".part")
        with httpx.stream("GET", url, follow_redirects=True, timeout=120) as r:
            r.raise_for_status()
            with open(tmp, "wb") as f:
                for chunk in r.iter_bytes(1 << 20):
                    f.write(chunk)
        if tmp.stat().st_size < min_bytes:
            tmp.unlink(missing_ok=True)
            raise RuntimeError(f"Download of {filename} looks incomplete")
        tmp.replace(path)
    return path
