import io

import pytest
from PIL import Image, ImageDraw

from app import xray
from test_api import DEV, client  # noqa: F401  (shared app + fixture)

REAL_WRONG_BODY_PART = xray.wrong_body_part  # before the autouse stub replaces it


def png(color=False, size=512) -> bytes:
    img = Image.new("RGB" if color else "L", (size, size), (200, 40, 40) if color else 30)
    if not color:
        d = ImageDraw.Draw(img)
        d.ellipse((80, 60, 230, 450), fill=120)  # rough "lungs"
        d.ellipse((280, 60, 430, 450), fill=120)
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


def fake_predict(_img):
    return [("Effusion", 0.82), ("Cardiomegaly", 0.65), ("Pneumonia", 0.12), ("", 0.5), ("Hernia", float("nan"))]


def fake_forward(img):
    return None, fake_predict(img)


@pytest.fixture(autouse=True)
def no_real_body_part_check(monkeypatch):
    """Tests use drawn images, so skip the real body-part model unless a test asks for it."""
    monkeypatch.setattr(xray, "wrong_body_part", lambda img, expected, features=None: None)


def test_xray_findings_sorted_and_labelled(client, monkeypatch):  # noqa: F811
    monkeypatch.setattr(xray, "_forward", fake_forward)
    r = client.post("/xray", headers=DEV, files={"file": ("chest.png", png(), "image/png")})
    assert r.status_code == 200, r.text
    body = r.json()
    keys = [f["key"] for f in body["findings"]]
    assert keys == ["Effusion", "Cardiomegaly", "Pneumonia"]  # blank and NaN dropped
    assert [f["level"] for f in body["findings"]] == ["likely", "possible", "unlikely"]
    assert body["findings"][0]["name"].startswith("Fluid around the lung")
    assert "not a diagnosis" in body["disclaimer"]


def test_xray_rejects_colour_photo(client, monkeypatch):  # noqa: F811
    monkeypatch.setattr(xray, "_forward", fake_forward)
    r = client.post("/xray", headers=DEV, files={"file": ("selfie.png", png(color=True), "image/png")})
    assert r.status_code == 422
    assert "colour photo" in r.json()["detail"]


def test_xray_rejects_wrong_body_part(client, monkeypatch):  # noqa: F811
    monkeypatch.setattr(xray, "_forward", fake_forward)
    monkeypatch.setattr(xray, "wrong_body_part", lambda img, expected, features=None:
                        "This looks like an arm, leg, hip or shoulder X-ray, not a chest X-ray. Choose Bones instead.")
    r = client.post("/xray", headers=DEV, files={"file": ("knee.png", png(), "image/png")})
    assert r.status_code == 422
    assert "Choose Bones" in r.json()["detail"]


def test_body_part_message(monkeypatch):
    np = pytest.importorskip("numpy")
    real = REAL_WRONG_BODY_PART
    # A toy head where feature 0 votes "bone" and feature 1 votes "chest".
    W = np.zeros((2, 4), dtype=np.float32)
    W[0, 2] = 5.0
    W[1, 0] = 5.0
    monkeypatch.setattr(xray, "_head", {"mu": np.zeros(2), "sd": np.ones(2), "W": W, "b": np.zeros(4),
                                        "classes": ["chest", "dental", "bone", "other"]})
    assert real(None, "chest", np.array([0.0, 1.0])) is None
    msg = real(None, "chest", np.array([1.0, 0.0]))
    assert msg.startswith("This looks like an arm, leg, hip or shoulder X-ray, not a chest X-ray")
    assert "Choose Bones" in msg


def test_xray_rejects_non_image(client):  # noqa: F811
    r = client.post("/xray", headers=DEV, files={"file": ("x.png", b"not an image", "image/png")})
    assert r.status_code == 400


def test_xray_needs_device_id(client):  # noqa: F811
    r = client.post("/xray", files={"file": ("chest.png", png(), "image/png")})
    assert r.status_code == 400


def wide_png(size=(1000, 500)) -> bytes:
    img = Image.new("L", size, 25)
    ImageDraw.Draw(img).rectangle((200, 150, 800, 350), fill=150)  # rough "teeth"
    buf = io.BytesIO()
    img.save(buf, "PNG")
    return buf.getvalue()


def test_dental_boxes_and_levels(client, monkeypatch):  # noqa: F811
    from app import dental

    monkeypatch.setattr(dental, "_predict", lambda img: [(0, 0.8, (100.0, 50.0, 200.0, 150.0)), (2, 0.5, (0.0, 0.0, 50.0, 50.0))])
    r = client.post("/xray", headers=DEV, data={"body_part": "dental"},
                    files={"file": ("opg.png", wide_png(), "image/png")})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["body_part"] == "dental"
    levels = {f["key"]: f["level"] for f in body["findings"]}
    assert levels == {"caries": "likely", "impacted_tooth": "possible", "periapical_lesion": "unlikely"}
    box = body["boxes"][0]
    assert box["label"] == "caries" and box["x"] == 0.1 and box["y"] == 0.1 and box["w"] == 0.1
    assert "dentist" in body["disclaimer"]


def test_dental_rejects_square_image(client, monkeypatch):  # noqa: F811
    from app import dental

    monkeypatch.setattr(dental, "_predict", lambda img: [])
    r = client.post("/xray", headers=DEV, data={"body_part": "dental"},
                    files={"file": ("chest.png", png(), "image/png")})
    assert r.status_code == 422
    assert "panoramic" in r.json()["detail"]


def test_bone_fracture_levels(client, monkeypatch):  # noqa: F811
    from app import bone

    def level_for(raw):
        monkeypatch.setattr(bone, "_raw_probability", lambda img: raw)
        r = client.post("/xray", headers=DEV, data={"body_part": "bone"},
                        files={"file": ("wrist.png", png(), "image/png")})
        assert r.status_code == 200, r.text
        body = r.json()
        assert body["body_part"] == "bone"
        [f] = body["findings"]
        assert f["key"] == "fracture"
        return f["level"], f["name"]

    assert level_for(0.95)[0] == "likely"
    assert level_for(0.05)[0] == "unlikely"
    level, name = level_for(0.5)  # under 80 % sure either way
    assert level == "possible" and "unclear" in name


def test_bone_rescaling_puts_threshold_at_half():
    from app import bone

    assert abs(bone._scale(bone.THRESHOLD) - 0.5) < 1e-9
    assert bone._scale(0.0) == 0.0 and abs(bone._scale(1.0) - 1.0) < 1e-9
    assert bone.UNLIKELY_BELOW < 0.5 < bone.LIKELY_ABOVE


def test_model_download_checks_sha256(tmp_path, monkeypatch):
    import pytest

    from app import models_store

    monkeypatch.setattr(models_store, "MODEL_DIR", tmp_path)
    (tmp_path / "m.onnx").write_bytes(b"x" * 10)  # present but wrong
    calls = []

    class FakeStream:
        def __init__(self, *a, **k):
            calls.append(a)

        def __enter__(self):
            return self

        def __exit__(self, *a):
            return False

        def raise_for_status(self):
            pass

        def iter_bytes(self, n):
            yield b"tampered!!"

    monkeypatch.setattr(models_store.httpx, "stream", FakeStream)
    with pytest.raises(RuntimeError, match="checksum"):
        models_store.fetch("m.onnx", "https://example.invalid/m", min_bytes=1, sha256="0" * 64)
    assert calls and not (tmp_path / "m.onnx.part").exists()


def test_unknown_body_part(client):  # noqa: F811
    r = client.post("/xray", headers=DEV, data={"body_part": "knee"},
                    files={"file": ("x.png", png(), "image/png")})
    assert r.status_code == 400


def test_16bit_png_is_scaled_not_clipped():
    np = pytest.importorskip("numpy")
    a = np.linspace(1000, 30000, 256 * 256).reshape(256, 256).astype(np.uint16)
    buf = io.BytesIO()
    Image.fromarray(a).save(buf, "PNG")
    img = xray.open_image(buf.getvalue())
    assert img.mode == "L"
    lo, hi = img.getextrema()
    assert lo < 10 and hi > 245  # full range kept; PIL's own conversion makes it all 255


def test_bundled_model_is_used_only_when_unaltered(tmp_path, monkeypatch):
    import hashlib

    from app import models_store

    monkeypatch.setattr(models_store, "BUNDLED_DIR", tmp_path)
    monkeypatch.setattr(models_store, "_verified", {})
    (tmp_path / "m.onnx").write_bytes(b"weights")
    good = hashlib.sha256(b"weights").hexdigest()
    assert models_store.bundled("m.onnx", good) == tmp_path / "m.onnx"
    monkeypatch.setattr(models_store, "_verified", {})  # results are cached per path
    assert models_store.bundled("m.onnx", "0" * 64) is None
    assert models_store.bundled("missing.onnx", good) is None


def test_committed_weights_match_their_pinned_hashes():
    """The model files in app/weights/ are the exact files the code expects."""
    from app import bone, dental, models_store, xray

    for name, sha in ((bone.BUNDLED_FILE, bone.BUNDLED_SHA256), (dental.MODEL_FILE, dental.MODEL_SHA256),
                      (xray.BUNDLED_WEIGHTS, xray.BUNDLED_SHA256)):
        assert (models_store.BUNDLED_DIR / name).is_file(), name
        assert models_store._sha256(models_store.BUNDLED_DIR / name) == sha, name
