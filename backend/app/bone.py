"""Bone fracture screening for hand, leg, hip and shoulder X-rays.

MediScan's own small classifier, trained on the public FracAtlas dataset
(CC BY 4.0, https://doi.org/10.6084/m9.figshare.22363012) on top of the frozen
TorchXRayVision DenseNet-121 image features that the chest check already
uses, so it needs no extra download. The classifier weights live in
``app/data/bone_head.npz``; test-set accuracy is in ``bone_head.npz.json``.

This is an experimental screening aid, not a diagnosis.
"""
from __future__ import annotations

import json
import threading
from pathlib import Path

from PIL import Image, ImageOps

from . import xray
from .xray import Finding

HEAD_FILE = Path(__file__).parent / "data" / "bone_head.npz"
MODEL_NAME = "MediScan FracAtlas classifier (TorchXRayVision DenseNet-121 features)"
RESOLUTION = 320

ABOUT = (
    "A break or crack in a bone. Signs on an X-ray include a dark line through the bone, a step in its edge "
    "or pieces out of line. Small and hairline fractures are easy to miss, so a doctor may order more views."
)


class BoneNotAvailable(RuntimeError):
    pass


class NotABoneXray(ValueError):
    pass


_head = None
_lock = threading.Lock()


def available() -> bool:
    return xray.available() and HEAD_FILE.exists()


def metrics() -> dict:
    try:
        return json.loads(HEAD_FILE.with_suffix(".npz.json").read_text())
    except Exception:
        return {}


def _load_head():
    global _head
    with _lock:
        if _head is None:
            if not HEAD_FILE.exists():
                raise BoneNotAvailable("The bone fracture model file is missing on this server")
            import numpy as np

            d = np.load(HEAD_FILE)
            hidden = int(d["hidden"])
            layers = [(d["1_weight"], d["1_bias"])]
            if hidden:
                layers.append((d["4_weight"], d["4_bias"]))
            _head = (d["mu"], d["sd"], float(d["threshold"]), layers)
    return _head


def _features(img: Image.Image):
    """Average of avg+max pooled DenseNet features over the image and its mirror."""
    try:
        model = xray._load()
    except xray.XrayNotAvailable as exc:
        raise BoneNotAvailable(str(exc)) from exc
    import numpy as np
    import torch
    import torch.nn.functional as F
    import torchxrayvision as xrv

    g = img.convert("L")
    w, h = g.size
    s = max(w, h)
    canvas = Image.new("L", (s, s), 0)
    canvas.paste(g, ((s - w) // 2, (s - h) // 2))
    a = np.asarray(canvas.resize((RESOLUTION, RESOLUTION), Image.BILINEAR), dtype=np.float32)
    x = torch.from_numpy(xrv.datasets.normalize(a, 255))[None, None]
    with torch.no_grad():
        fs = []
        for xx in (x, torch.flip(x, dims=[3])):
            f = F.relu(model.features(xx))
            fs.append(torch.cat([F.adaptive_avg_pool2d(f, 1).flatten(1), F.adaptive_max_pool2d(f, 1).flatten(1)], 1))
    return ((fs[0] + fs[1]) / 2).numpy()[0]


def _predict(img: Image.Image) -> float:
    """Fracture score rescaled so 0.5 is the tuned decision point."""
    import numpy as np

    mu, sd, threshold, layers = _load_head()
    z = (_features(img) - mu) / sd
    for i, (w, b) in enumerate(layers):
        z = w @ z + b
        if i < len(layers) - 1:
            z = np.maximum(z, 0)
    p = float(1 / (1 + np.exp(-z[0])))
    return 0.5 * p / threshold if p < threshold else 0.5 + 0.5 * (p - threshold) / (1 - threshold)


def analyse(img: Image.Image) -> list[Finding]:
    img = ImageOps.exif_transpose(img)
    try:
        xray.check_looks_like_xray(img)
    except xray.NotAChestXray as exc:
        raise NotABoneXray(str(exc).replace("chest X-ray", "bone X-ray")) from exc
    problem = xray.wrong_body_part(img, "bone")
    if problem:
        raise NotABoneXray(problem)
    p = min(max(_predict(img), 0.0), 1.0)
    level = "likely" if p >= 0.75 else "possible" if p >= 0.5 else "unlikely"
    return [Finding(key="fracture", name="Fracture (broken bone)", probability=round(p, 3), level=level, about=ABOUT)]
