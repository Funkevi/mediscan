"""Chest X-ray screening with TorchXRayVision (optional).

Uses the open DenseNet-121 model trained on eight public chest X-ray datasets
(NIH, PadChest, CheXpert, MIMIC and others). It scores 18 findings. It is a
research model, not a diagnostic device: results are for education and must
be confirmed by a radiologist.

Torch and the model are imported lazily so the rest of the API runs without
them. Install them with `pip install -r requirements-xray.txt`.
"""

from __future__ import annotations

import contextlib
import io
import os
import threading
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageOps

MODEL_NAME = os.getenv("XRAY_MODEL", "densenet121-res224-all")
CACHE_DIR = os.getenv("XRAY_CACHE_DIR") or None  # default: ~/.torchxrayvision
# The default weights are bundled in app/weights/ (see its README) and used when unaltered.
BUNDLED_WEIGHTS = "nih-pc-chex-mimic_ch-google-openi-kaggle-densenet121-d121-tw-lr001-rot45-tr15-sc15-seed0-best.pt"
BUNDLED_SHA256 = "56524913dd16a906422e8d8b66a7a5c46be1d82eb7ac012d8103776f1aa68899"
TORCH_THREADS = int(os.getenv("XRAY_TORCH_THREADS", "0"))  # 0 = PyTorch's default

# Plain-language names and explanations for each finding the model scores.
FINDINGS: dict[str, tuple[str, str]] = {
    "Atelectasis": ("Collapsed lung area (atelectasis)",
                    "Part of a lung is not fully inflated. Common after surgery, with mucus plugs or shallow breathing; usually treatable."),
    "Consolidation": ("Consolidation",
                      "An area of lung filled with fluid or pus instead of air, often due to infection such as pneumonia."),
    "Infiltration": ("Infiltrate",
                     "Something denser than air (fluid, cells or inflammation) is present in the lung tissue. It is a broad sign with many causes."),
    "Pneumothorax": ("Collapsed lung from air leak (pneumothorax)",
                     "Air has leaked between the lung and the chest wall. A large one is an emergency: sudden chest pain or breathlessness needs urgent care."),
    "Edema": ("Fluid in the lungs (pulmonary oedema)",
              "Fluid has built up in the lungs, often because the heart is not pumping well or from kidney problems."),
    "Emphysema": ("Emphysema",
                  "Air sacs in the lungs are damaged and over-inflated, usually from long-term smoking. Part of COPD."),
    "Fibrosis": ("Lung scarring (fibrosis)",
                 "Scar tissue in the lungs that can make them stiff. Causes include old infections, some medicines and lung diseases."),
    "Effusion": ("Fluid around the lung (pleural effusion)",
                 "Fluid has collected between the lung and chest wall. Causes include infection, heart failure and other conditions."),
    "Pneumonia": ("Pneumonia",
                  "A lung infection. Usually treated with antibiotics if bacterial; a doctor confirms it with symptoms and examination."),
    "Pleural_Thickening": ("Pleural thickening",
                           "The lining around the lung is thickened, often from an old infection, injury or asbestos exposure."),
    "Cardiomegaly": ("Enlarged heart (cardiomegaly)",
                     "The heart looks larger than usual. It can reflect high blood pressure, valve or muscle disease, or simply how the image was taken."),
    "Nodule": ("Lung nodule",
               "A small round spot in the lung. Most are harmless (old infection), but some need follow-up imaging."),
    "Mass": ("Lung mass",
             "A larger spot or growth in the chest (over 3 cm). This needs prompt follow-up with a doctor."),
    "Hernia": ("Hiatus hernia",
               "Part of the stomach has pushed up into the chest. Often found by chance and may cause heartburn."),
    "Lung Lesion": ("Lung lesion",
                    "An abnormal area in the lung. It is a general term; further tests show what it is."),
    "Fracture": ("Rib or bone fracture",
                 "A possible break in a rib, collarbone or spine bone visible on the X-ray."),
    "Lung Opacity": ("Lung opacity",
                     "A hazy or white area in the lung. It is a general sign seen with infection, fluid, scarring and other causes."),
    "Enlarged Cardiomediastinum": ("Widened centre of the chest",
                                   "The space holding the heart and large blood vessels looks wider than usual. Often due to positioning, but sometimes needs checking."),
}


class XrayNotAvailable(RuntimeError):
    pass


class NotAChestXray(ValueError):
    pass


@dataclass
class Finding:
    key: str
    name: str
    probability: float
    level: str  # "likely" | "possible" | "unlikely"
    about: str


_model = None
_lock = threading.Lock()


def available() -> bool:
    try:
        import torchxrayvision  # noqa: F401
        return True
    except Exception:
        return False


def _load():
    global _model
    with _lock:
        if _model is None:
            try:
                import torch
                import torchxrayvision as xrv
            except Exception as exc:  # pragma: no cover - depends on install
                raise XrayNotAvailable(
                    "X-ray analysis is not installed on this server (pip install -r requirements-xray.txt)"
                ) from exc
            # Real X-rays drive many DenseNet activations to tiny "denormal"
            # floats, which x86 CPUs process up to 100x slower. Flushing them to
            # zero took one X-ray from 15 s to 0.3 s in testing, with no
            # meaningful change to the scores.
            torch.set_flush_denormal(True)
            if TORCH_THREADS:
                torch.set_num_threads(TORCH_THREADS)
            # Without the bundled file, the first load downloads the weights and prints a progress bar
            # that some consoles (Windows cp1252) cannot encode; capture it.
            from . import models_store

            cache_dir = CACHE_DIR
            if MODEL_NAME == "densenet121-res224-all" and models_store.bundled(BUNDLED_WEIGHTS, BUNDLED_SHA256):
                cache_dir = str(models_store.BUNDLED_DIR)
            with contextlib.redirect_stdout(io.StringIO()):
                model = xrv.models.DenseNet(weights=MODEL_NAME, cache_dir=cache_dir)
            model.eval()
            _model = model
    return _model


def _is_colour_photo(rgb: Image.Image) -> bool:
    """True for genuinely colourful images.

    Photos of films are often tinted (blue lightbox, warm room light), so a
    plain saturation test rejects real X-rays. A tinted greyscale picture has
    every pixel's colour along one direction; a colour photo does not. So we
    measure the colour left over after removing the single main tint, plus a
    cap on how strong that tint may be.
    """
    try:
        import numpy as np
    except ImportError:  # pragma: no cover - numpy ships with the X-ray extras
        hsv = rgb.convert("HSV")
        return sum(hsv.getdata(1)) / (rgb.width * rgb.height) > 40
    a = np.asarray(rgb, dtype=np.float32).reshape(-1, 3)
    chroma = a - a.mean(axis=1, keepdims=True)
    tint = np.linalg.svd(chroma, full_matrices=False)[2][0]
    resid = np.linalg.norm(chroma - np.outer(chroma @ tint, tint), axis=1)
    return float(np.percentile(resid, 95)) > 14 or float(np.linalg.norm(chroma, axis=1).mean()) > 40


def check_looks_like_xray(img: Image.Image) -> None:
    """Reject photos that are clearly not X-rays (colourful or tiny images).

    This only catches obvious mistakes; the model cannot tell a knee X-ray
    from a chest X-ray, which is why the app asks for chest X-rays only.
    """
    if min(img.size) < 128:
        raise NotAChestXray("The image is too small. Use an X-ray image at least 256 pixels wide.")
    rgb = img.convert("RGB").resize((128, 128))
    if _is_colour_photo(rgb):
        raise NotAChestXray(
            "This looks like a colour photo, not an X-ray. Upload a picture or scan of a chest X-ray."
        )


def _level(p: float) -> str:
    # Outputs are rescaled so 0.5 is the model's tuned decision point. Scores
    # just over 0.5 are borderline and common on normal films, so only flag
    # findings clearly above it.
    if p >= 0.75:
        return "likely"
    if p >= 0.6:
        return "possible"
    return "unlikely"


def _forward(img: Image.Image):
    """One pass of the model: pooled image features and (pathology, score) pairs."""
    model = _load()
    import numpy as np
    import torch
    import torchxrayvision as xrv

    gray = np.asarray(img.convert("L"), dtype=np.float32)
    arr = xrv.datasets.normalize(gray, 255)[None, ...]  # (1, H, W) in [-1024, 1024]
    arr = xrv.datasets.XRayCenterCrop()(arr)
    arr = xrv.datasets.XRayResizer(224)(arr)
    # Set again on every call: creating an ONNX Runtime session (bone and dental
    # models) resets it, and the check then runs ~20x slower (0.3 s -> 7 s).
    torch.set_flush_denormal(True)
    with torch.no_grad():
        # Same steps as DenseNet.forward, keeping the features for the body-part check.
        feats = model.features2(torch.from_numpy(arr)[None, ...])
        out = model.classifier(feats)
        if getattr(model, "op_threshs", None) is not None:
            out = xrv.models.op_norm(torch.sigmoid(out), model.op_threshs)
    return feats[0].numpy(), [(k, float(p)) for k, p in zip(model.pathologies, out[0].numpy())]


def _predict(img: Image.Image) -> list[tuple[str, float]]:
    """Run the model on a PIL image; returns (pathology, score) pairs."""
    return _forward(img)[1]


# --- Which body part is this? -------------------------------------------
# A small linear head on the chest model's own image features, trained by
# MediScan on public X-rays (chest, panoramic dental, arm/leg/hip/shoulder and
# other: skull, spine, abdomen, CT/MRI/ultrasound images, documents, photos).
# It stops each check from scoring an X-ray of the wrong body part.
BODYPART_HEAD = Path(__file__).parent / "data" / "bodypart_head.npz"
BODY_PARTS = ("chest", "dental", "bone", "other")
_PART_NAMES = {
    "chest": "a chest X-ray",
    "dental": "a dental X-ray",
    "bone": "an arm, leg, hip or shoulder X-ray",
    "other": "a different kind of image (for example a skull, spine or belly X-ray, a CT or MRI image, or a document)",
}
_PART_CHOICE = {"chest": "Chest", "dental": "Teeth", "bone": "Bones"}
# Reject only when the head is confident the image is something else. A wrong
# rejection blocks a genuine X-ray; a miss just scores it as before. On held-out
# Wikimedia Commons X-rays this rejected every non-chest image for the chest
# check without rejecting any chest, dental or limb X-ray in its own check.
ACCEPT_ABOVE = 0.15
_head = None


def _load_head():
    global _head
    if _head is None and BODYPART_HEAD.exists():
        import numpy as np

        with np.load(BODYPART_HEAD) as z:
            _head = {k: z[k] for k in ("mu", "sd", "W", "b")}
            _head["classes"] = [str(c) for c in z["classes"]]
    return _head


def body_part_probabilities(features) -> dict[str, float] | None:
    """Probability of each body part from pooled features, or None without the head file."""
    head = _load_head()
    if head is None:
        return None
    import numpy as np

    z = ((features - head["mu"]) / head["sd"]) @ head["W"] + head["b"]
    p = np.exp(z - z.max())
    p /= p.sum()
    return {c: float(v) for c, v in zip(head["classes"], p)}


def wrong_body_part(img: Image.Image, expected: str, features=None) -> str | None:
    """A message for the user if the image is not the expected body part, else None."""
    if features is None:
        if _load_head() is None:
            return None
        features = _forward(img)[0]
    probs = body_part_probabilities(features)
    if probs is None or probs.get(expected, 0.0) >= ACCEPT_ABOVE:
        return None
    guess = max(probs, key=probs.get)
    msg = f"This looks like {_PART_NAMES[guess]}, not {_PART_NAMES[expected]}."
    if guess in _PART_CHOICE:
        msg += f" Choose {_PART_CHOICE[guess]} instead."
    else:
        msg += " MediScan can check chest, dental (panoramic) and arm, leg, hip or shoulder X-rays."
    return msg


def open_image(data: bytes) -> Image.Image:
    try:
        img = Image.open(io.BytesIO(data))
        img = ImageOps.exif_transpose(img)
        img.load()
    except Exception as exc:
        raise ValueError("The file is not a readable image") from exc
    return to_8bit(img)


def to_8bit(img: Image.Image) -> Image.Image:
    """Scale 16-bit and float images (common for X-ray PNG/TIFF exports) to 8-bit greyscale.

    PIL's own conversion clips 16-bit values to 255, which turns most of
    the X-ray white.
    """
    if img.mode not in ("I", "I;16", "I;16B", "I;16L", "I;16N", "F"):
        return img
    import numpy as np

    a = np.asarray(img, dtype=np.float32)
    lo, hi = np.percentile(a, (0.5, 99.5))
    if hi <= lo:
        hi = lo + 1
    return Image.fromarray(np.clip((a - lo) / (hi - lo) * 255, 0, 255).astype(np.uint8), "L")


def analyse(data: bytes | Image.Image) -> list[Finding]:
    """Score one chest X-ray image. Returns findings, most likely first."""
    img = data if isinstance(data, Image.Image) else open_image(data)
    check_looks_like_xray(img)
    features, scores = _forward(img)
    problem = wrong_body_part(img, "chest", features)
    if problem:
        raise NotAChestXray(problem)

    findings = []
    for key, p in scores:
        if not key or key not in FINDINGS or p != p:  # p != p skips NaN
            continue
        p = min(max(p, 0.0), 1.0)
        name, about = FINDINGS[key]
        findings.append(Finding(key=key, name=name, probability=round(p, 3), level=_level(p), about=about))
    findings.sort(key=lambda f: f.probability, reverse=True)
    return findings
