"""Dental panoramic X-ray screening (optional).

Uses the open YOLO11-N detector by Liodon AI
(https://huggingface.co/liodon-ai/dental-panoramic-detector), trained on
DENTEX and OralXrays-9. It marks tooth decay, infection at the root tip
(periapical lesion) and impacted teeth. Reported precision and recall are
about 0.6, so it is a screening hint, not a diagnosis.

Licence: the weights are CC BY-NC 4.0 (non-commercial) and derive from
Ultralytics YOLO11 (AGPL-3.0). A copy is bundled in app/weights/ (with its
licence); if it is missing it is downloaded on first use. Needs `onnxruntime` (requirements-xray.txt).
"""

from __future__ import annotations

import threading
from dataclasses import dataclass, field

from PIL import Image

from . import models_store

MODEL_FILE = "dental-panoramic-yolo11n.onnx"
MODEL_URL = "https://huggingface.co/liodon-ai/dental-panoramic-detector/resolve/8bef2036b099e80e51f93f24de4b0c0edd366256/best.onnx"
MODEL_SHA256 = "4cee38b54203634d895ed30a8910f5d7c4cefe22b18f9116b5561d9dd6e83a71"
CONF = 0.45  # the model card's recommended settings
IOU = 0.35
SIZE = 640

CLASSES = {
    0: ("caries", "Tooth decay (caries)",
        "A cavity or soft spot where decay has damaged the tooth. Early decay can be filled; deep decay may need a root canal."),
    1: ("periapical_lesion", "Infection at the root tip (periapical lesion)",
        "A dark area around the tip of a tooth root, usually from an infection inside the tooth. Often treated with a root canal or extraction."),
    2: ("impacted_tooth", "Impacted tooth",
        "A tooth (often a wisdom tooth) that is stuck under the gum or bone and cannot come through properly. Many cause no problems; some need removal."),
}


class DentalNotAvailable(RuntimeError):
    pass


class NotADentalXray(ValueError):
    pass


@dataclass
class Box:
    label: str
    score: float
    x: float  # left, 0-1 of image width
    y: float  # top, 0-1 of image height
    w: float
    h: float


@dataclass
class DentalResult:
    findings: list = field(default_factory=list)
    boxes: list[Box] = field(default_factory=list)


_session = None
_lock = threading.Lock()


def available() -> bool:
    try:
        import onnxruntime  # noqa: F401
        return True
    except Exception:
        return False


def _load():
    global _session
    with _lock:
        if _session is None:
            try:
                import onnxruntime as ort
            except Exception as exc:  # pragma: no cover
                raise DentalNotAvailable(
                    "Dental X-ray analysis is not installed on this server (pip install -r requirements-xray.txt)"
                ) from exc
            path = models_store.bundled(MODEL_FILE, MODEL_SHA256)
            if path is None:
                try:
                    path = models_store.fetch(MODEL_FILE, MODEL_URL, sha256=MODEL_SHA256)
                except Exception as exc:
                    raise DentalNotAvailable(f"The dental model could not be downloaded: {exc}") from exc
            _session = ort.InferenceSession(str(path), models_store.session_options(ort), providers=["CPUExecutionProvider"])
    return _session


def check_looks_like_panoramic(img: Image.Image) -> None:
    from .xray import NotAChestXray, check_looks_like_xray

    try:
        check_looks_like_xray(img)
    except NotAChestXray as exc:
        raise NotADentalXray(str(exc).replace("chest X-ray", "dental X-ray")) from exc
    w, h = img.size
    if w / h < 1.3:
        raise NotADentalXray(
            "This does not look like a panoramic dental X-ray (the wide, full-mouth view). "
            "The model only understands panoramic X-rays, not single-tooth or bitewing films."
        )
    from .xray import XrayNotAvailable, wrong_body_part

    try:
        problem = wrong_body_part(img, "dental")
    except XrayNotAvailable:  # the body-part check needs the chest model; skip without it
        problem = None
    if problem:
        raise NotADentalXray(problem)


def _iou(a, b) -> float:
    ix = max(0.0, min(a[2], b[2]) - max(a[0], b[0]))
    iy = max(0.0, min(a[3], b[3]) - max(a[1], b[1]))
    inter = ix * iy
    union = (a[2] - a[0]) * (a[3] - a[1]) + (b[2] - b[0]) * (b[3] - b[1]) - inter
    return inter / union if union > 0 else 0.0


def _predict(img: Image.Image) -> list[tuple[int, float, tuple[float, float, float, float]]]:
    """Returns (class id, score, (x1, y1, x2, y2) in original pixels)."""
    import numpy as np

    sess = _load()
    w, h = img.size
    scale = SIZE / max(w, h)
    nw, nh = round(w * scale), round(h * scale)
    canvas = Image.new("RGB", (SIZE, SIZE), (114, 114, 114))
    px, py = (SIZE - nw) // 2, (SIZE - nh) // 2
    canvas.paste(img.convert("RGB").resize((nw, nh), Image.BILINEAR), (px, py))
    x = np.asarray(canvas, dtype=np.float32).transpose(2, 0, 1)[None] / 255.0
    out = sess.run(None, {sess.get_inputs()[0].name: x})[0][0].T  # (8400, 4 + classes)

    dets = []
    for row in out:
        cls = int(row[4:].argmax())
        score = float(row[4 + cls])
        if score < CONF:
            continue
        cx, cy, bw, bh = (float(v) for v in row[:4])
        x1, y1 = (cx - bw / 2 - px) / scale, (cy - bh / 2 - py) / scale
        x2, y2 = (cx + bw / 2 - px) / scale, (cy + bh / 2 - py) / scale
        dets.append((cls, score, (max(0, x1), max(0, y1), min(w, x2), min(h, y2))))

    # Per-class non-maximum suppression.
    dets.sort(key=lambda d: d[1], reverse=True)
    kept: list = []
    for d in dets:
        if all(k[0] != d[0] or _iou(k[2], d[2]) < IOU for k in kept):
            kept.append(d)
    return kept


def analyse(img: Image.Image) -> DentalResult:
    from .xray import Finding

    check_looks_like_panoramic(img)
    w, h = img.size
    dets = _predict(img)
    res = DentalResult()
    for cls, (key, name, about) in CLASSES.items():
        hits = [d for d in dets if d[0] == cls]
        top = max((d[1] for d in hits), default=0.0)
        level = "likely" if top >= 0.65 else "possible" if hits else "unlikely"
        label = f"{name}: {len(hits)} area{'s' if len(hits) != 1 else ''} marked" if hits else name
        res.findings.append(Finding(key=key, name=label, probability=round(top, 3), level=level, about=about))
    res.findings.sort(key=lambda f: f.probability, reverse=True)
    for cls, score, (x1, y1, x2, y2) in dets:
        res.boxes.append(Box(label=CLASSES[cls][0], score=round(score, 3),
                             x=round(x1 / w, 4), y=round(y1 / h, 4), w=round((x2 - x1) / w, 4), h=round((y2 - y1) / h, 4)))
    return res
