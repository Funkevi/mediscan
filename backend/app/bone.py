"""Bone fracture screening for hand, leg, hip and shoulder X-rays (optional, experimental).

Uses the open ConvNeXt-Tiny fracture classifier by Muzammal Hussain
(https://huggingface.co/MHkhan50/fracatlas-convnext-tiny, MIT licence), fine-tuned
end to end on the public FracAtlas dataset (CC BY 4.0). It reports AUROC 0.92 on
FracAtlas's own test split. MediScan tested it on X-rays from other hospitals it
never saw: AUROC 0.69 on 2,000 children's wrist X-rays (GRAZPEDWRI-DX) and 0.67 on
800 images of the Hemg set, so it misses many fractures elsewhere. It is a hint,
not a diagnosis.

A half-precision (FP16) copy, 56 MB instead of 111 MB, is bundled in app/weights/.
On 800 outside X-rays it gave the same decision as the original on 99.9 % of
images (largest score change 0.004). If the bundled copy is missing, the original
is downloaded once, pinned to one revision and checked against its SHA-256.
Needs `onnxruntime` (requirements-xray.txt).
"""
from __future__ import annotations

import threading

from PIL import Image, ImageOps

from . import models_store, xray
from .xray import Finding

REVISION = "797305059cbdf5d360970d3a378c21f91481d589"
MODEL_FILE = "fracatlas-convnext-tiny.onnx"
MODEL_URL = f"https://huggingface.co/MHkhan50/fracatlas-convnext-tiny/resolve/{REVISION}/convnext_tiny_fracatlas.onnx"
MODEL_SHA256 = "5b11911f36cbde277bbc250db145701e076d1444433c5fcf7fc28710f32c2688"
BUNDLED_FILE = "fracatlas-convnext-tiny-fp16.onnx"
BUNDLED_SHA256 = "d71219b3f4f3d1962f297965145948333737298be0aa182cc0fbdd2345c505e4"
MODEL_NAME = "FracAtlas ConvNeXt-Tiny (MHkhan50, MIT)"

# From the model's config.json: preprocessing, temperature scaling and the
# validation-chosen threshold. Below 80 % confidence either way the card says
# to refer the image instead of answering.
SIZE = 384
MEAN = (0.485, 0.456, 0.406)
STD = (0.229, 0.224, 0.225)
TEMPERATURE = 1.7511969803361616
THRESHOLD = 0.37005003067843817
CONFIDENT = 0.8

ABOUT = (
    "A break or crack in a bone. Signs on an X-ray include a dark line through the bone, a step in its edge "
    "or pieces out of line. Small and hairline fractures are easy to miss, so a doctor may order more views."
)
UNSURE_ABOUT = (
    "The model could not decide on this X-ray. That is common with small fractures, unusual views and "
    "children's bones. Please have a doctor look at it, especially if there is pain or swelling."
)


class BoneNotAvailable(RuntimeError):
    pass


class NotABoneXray(ValueError):
    pass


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
                raise BoneNotAvailable(
                    "Bone X-ray analysis is not installed on this server (pip install -r requirements-xray.txt)"
                ) from exc
            path = models_store.bundled(BUNDLED_FILE, BUNDLED_SHA256)
            if path is None:
                try:
                    path = models_store.fetch(MODEL_FILE, MODEL_URL, min_bytes=100_000_000, sha256=MODEL_SHA256)
                except Exception as exc:
                    raise BoneNotAvailable(f"The bone fracture model could not be downloaded: {exc}") from exc
            _session = ort.InferenceSession(str(path), models_store.session_options(ort), providers=["CPUExecutionProvider"])
    return _session


def _scale(p: float) -> float:
    """Map a probability so the model's threshold sits at 0.5 (what the app's levels expect)."""
    return 0.5 * p / THRESHOLD if p < THRESHOLD else 0.5 + 0.5 * (p - THRESHOLD) / (1 - THRESHOLD)


LIKELY_ABOVE = _scale(CONFIDENT)        # confident "fracture"
UNLIKELY_BELOW = _scale(1 - CONFIDENT)  # confident "no fracture"


def _raw_probability(img: Image.Image) -> float:
    import numpy as np

    sess = _load()
    g = img.convert("L")
    s = SIZE / max(g.size)
    w, h = max(1, round(g.width * s)), max(1, round(g.height * s))
    canvas = Image.new("L", (SIZE, SIZE))
    canvas.paste(g.resize((w, h), Image.BILINEAR), ((SIZE - w) // 2, (SIZE - h) // 2))
    a = np.asarray(canvas, dtype=np.float32) / 255.0
    x = np.stack([(a - m) / sd for m, sd in zip(MEAN, STD)])[None].astype(np.float32)
    logit = float(sess.run(None, {"image": x})[0][0, 0])
    return float(1 / (1 + np.exp(-logit / TEMPERATURE)))


def _predict(img: Image.Image) -> float:
    """Fracture score rescaled so 0.5 is the model's decision point."""
    return _scale(_raw_probability(img))


def analyse(img: Image.Image) -> list[Finding]:
    img = ImageOps.exif_transpose(img)
    try:
        xray.check_looks_like_xray(img)
    except xray.NotAChestXray as exc:
        raise NotABoneXray(str(exc).replace("chest X-ray", "bone X-ray")) from exc
    try:
        problem = xray.wrong_body_part(img, "bone")
    except xray.XrayNotAvailable:  # the body-part check needs the chest model; skip without it
        problem = None
    if problem:
        raise NotABoneXray(problem)
    p = min(max(_predict(img), 0.0), 1.0)
    if p >= LIKELY_ABOVE:
        return [Finding(key="fracture", name="Fracture (broken bone)", probability=round(p, 3), level="likely", about=ABOUT)]
    if p <= UNLIKELY_BELOW:
        return [Finding(key="fracture", name="Fracture (broken bone)", probability=round(p, 3), level="unlikely", about=ABOUT)]
    return [Finding(key="fracture", name="Fracture: unclear, get it checked", probability=round(p, 3),
                    level="possible", about=UNSURE_ABOUT)]
