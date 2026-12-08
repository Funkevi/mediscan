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

from PIL import Image, ImageOps

MODEL_NAME = os.getenv("XRAY_MODEL", "densenet121-res224-all")
CACHE_DIR = os.getenv("XRAY_CACHE_DIR") or None  # default: ~/.torchxrayvision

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
                import torch  # noqa: F401
                import torchxrayvision as xrv
            except Exception as exc:  # pragma: no cover - depends on install
                raise XrayNotAvailable(
                    "X-ray analysis is not installed on this server (pip install -r requirements-xray.txt)"
                ) from exc
            # The first load downloads the weights and prints a progress bar
            # that some consoles (Windows cp1252) cannot encode; capture it.
            with contextlib.redirect_stdout(io.StringIO()):
                model = xrv.models.DenseNet(weights=MODEL_NAME, cache_dir=CACHE_DIR)
            model.eval()
            _model = model
    return _model


def check_looks_like_xray(img: Image.Image) -> None:
    """Reject photos that are clearly not X-rays (colourful or tiny images).

    This only catches obvious mistakes; the model cannot tell a knee X-ray
    from a chest X-ray, which is why the app asks for chest X-rays only.
    """
    if min(img.size) < 128:
        raise NotAChestXray("The image is too small. Use an X-ray image at least 256 pixels wide.")
    rgb = img.convert("RGB").resize((128, 128))
    hsv = rgb.convert("HSV")
    sat = sum(hsv.getdata(1)) / (128 * 128)  # 0-255
    if sat > 40:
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


def _predict(img: Image.Image) -> list[tuple[str, float]]:
    """Run the model on a PIL image; returns (pathology, score) pairs."""
    model = _load()
    import numpy as np
    import torch
    import torchxrayvision as xrv

    gray = np.asarray(img.convert("L"), dtype=np.float32)
    arr = xrv.datasets.normalize(gray, 255)[None, ...]  # (1, H, W) in [-1024, 1024]
    arr = xrv.datasets.XRayCenterCrop()(arr)
    arr = xrv.datasets.XRayResizer(224)(arr)
    with torch.no_grad():
        out = model(torch.from_numpy(arr)[None, ...])[0].numpy()
    return [(k, float(p)) for k, p in zip(model.pathologies, out)]


def open_image(data: bytes) -> Image.Image:
    try:
        img = Image.open(io.BytesIO(data))
        img = ImageOps.exif_transpose(img)
        img.load()
    except Exception as exc:
        raise ValueError("The file is not a readable image") from exc
    return img


def analyse(data: bytes | Image.Image) -> list[Finding]:
    """Score one chest X-ray image. Returns findings, most likely first."""
    img = data if isinstance(data, Image.Image) else open_image(data)
    check_looks_like_xray(img)

    findings = []
    for key, p in _predict(img):
        if not key or key not in FINDINGS or p != p:  # p != p skips NaN
            continue
        p = min(max(p, 0.0), 1.0)
        name, about = FINDINGS[key]
        findings.append(Finding(key=key, name=name, probability=round(p, 3), level=_level(p), about=about))
    findings.sort(key=lambda f: f.probability, reverse=True)
    return findings
