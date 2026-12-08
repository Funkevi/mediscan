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
