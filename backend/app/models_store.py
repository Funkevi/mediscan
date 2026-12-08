"""Where optional imaging models live: bundled in the repository, or fetched on first use."""

from __future__ import annotations

import hashlib
import os
import threading
from pathlib import Path

import httpx

# Model files committed with the code (see weights/README.md). Used first, so the
# server works offline; the download is only a fallback if a file is missing.
BUNDLED_DIR = Path(__file__).parent / "weights"
MODEL_DIR = Path(os.getenv("MEDISCAN_MODEL_DIR") or Path.home() / ".mediscan" / "models")
_lock = threading.Lock()
_verified: dict[Path, bool] = {}


def bundled(filename: str, sha256: str) -> Path | None:
    """The bundled copy of a model file, if present and unaltered."""
    path = BUNDLED_DIR / filename
    if not path.is_file():
        return None
    with _lock:
        if path not in _verified:
            _verified[path] = _sha256(path) == sha256
    return path if _verified[path] else None


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def fetch(filename: str, url: str, min_bytes: int = 1_000_000, sha256: str | None = None) -> Path:
    """Return the local path of a model file, downloading it once if missing.

    With `sha256`, a file that does not match is refused (and re-downloaded once).
    """
    path = MODEL_DIR / filename
    with _lock:
        if path.exists() and path.stat().st_size >= min_bytes and (sha256 is None or _sha256(path) == sha256):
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
        if sha256 is not None and _sha256(tmp) != sha256:
            tmp.unlink(missing_ok=True)
            raise RuntimeError(f"Download of {filename} does not match its expected checksum")
        tmp.replace(path)
    return path


def session_options(ort):
    """ONNX Runtime options that share the CPU politely with PyTorch.

    By default ONNX Runtime's worker threads keep spinning (busy-waiting) after
    each run, using CPU that the PyTorch chest and body-part checks need.
    """
    so = ort.SessionOptions()
    so.add_session_config_entry("session.intra_op.allow_spinning", "0")
    so.add_session_config_entry("session.inter_op.allow_spinning", "0")
    return so
