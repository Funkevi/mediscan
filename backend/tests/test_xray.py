import io

from PIL import Image, ImageDraw

from app import xray
from test_api import DEV, client  # noqa: F401  (shared app + fixture)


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


def test_xray_findings_sorted_and_labelled(client, monkeypatch):  # noqa: F811
    monkeypatch.setattr(xray, "_predict", fake_predict)
    r = client.post("/xray", headers=DEV, files={"file": ("chest.png", png(), "image/png")})
    assert r.status_code == 200, r.text
    body = r.json()
    keys = [f["key"] for f in body["findings"]]
    assert keys == ["Effusion", "Cardiomegaly", "Pneumonia"]  # blank and NaN dropped
    assert [f["level"] for f in body["findings"]] == ["likely", "possible", "unlikely"]
    assert body["findings"][0]["name"].startswith("Fluid around the lung")
    assert "not a diagnosis" in body["disclaimer"]


def test_xray_rejects_colour_photo(client, monkeypatch):  # noqa: F811
    monkeypatch.setattr(xray, "_predict", fake_predict)
    r = client.post("/xray", headers=DEV, files={"file": ("selfie.png", png(color=True), "image/png")})
    assert r.status_code == 422
    assert "colour photo" in r.json()["detail"]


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

    monkeypatch.setattr(bone, "_predict", lambda img: 0.81)
    r = client.post("/xray", headers=DEV, data={"body_part": "bone"},
                    files={"file": ("wrist.png", png(), "image/png")})
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["body_part"] == "bone"
    assert [(f["key"], f["level"]) for f in body["findings"]] == [("fracture", "likely")]


def test_bone_rescaling_puts_threshold_at_half(monkeypatch):
    import pytest

    np = pytest.importorskip("numpy")

    from app import bone

    # One-layer head whose logit equals the first feature; threshold 0.2.
    w = np.zeros((1, 3), dtype=np.float32)
    w[0, 0] = 1
    monkeypatch.setattr(bone, "_head", (np.zeros(3), np.ones(3), 0.2, [(w, np.zeros(1))]))
    logit = float(np.log(0.2 / 0.8))
    monkeypatch.setattr(bone, "_features", lambda img: np.array([logit, 0, 0], dtype=np.float32))
    assert abs(bone._predict(None) - 0.5) < 1e-6


def test_unknown_body_part(client):  # noqa: F811
    r = client.post("/xray", headers=DEV, data={"body_part": "knee"},
                    files={"file": ("x.png", png(), "image/png")})
    assert r.status_code == 400
