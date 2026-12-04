"""Server-side OCR for clients that have no local engine (for example desktop without Tesseract)."""

import io

from PIL import Image, ImageOps

MAX_PIXELS = 25_000_000


class OcrNotAvailable(RuntimeError):
    pass


def image_to_text(data: bytes) -> str:
    try:
        import pytesseract
    except ImportError as exc:  # pragma: no cover - depends on the install
        raise OcrNotAvailable("pytesseract is not installed") from exc

    Image.MAX_IMAGE_PIXELS = MAX_PIXELS
    img = Image.open(io.BytesIO(data))
    img = ImageOps.exif_transpose(img).convert("L")
    # Upscale small photos: Tesseract reads ~300 DPI text best.
    if img.width < 1500:
        scale = 1500 / img.width
        img = img.resize((int(img.width * scale), int(img.height * scale)))
    try:
        return pytesseract.image_to_string(img, config="--psm 6")
    except pytesseract.TesseractNotFoundError as exc:
        raise OcrNotAvailable("the tesseract program is not installed on the server") from exc
