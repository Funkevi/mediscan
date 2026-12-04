import io
import os

os.environ["DATABASE_URL"] = "sqlite://"  # in-memory, set before the app imports
os.environ.pop("OLLAMA_URL", None)

import pytest
from fastapi.testclient import TestClient
from PIL import Image
from sqlalchemy.pool import StaticPool

from app import db as dbmod

# One shared in-memory connection so every session sees the same tables.
dbmod.engine = dbmod.create_engine(
    "sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool
)
dbmod.SessionLocal.configure(bind=dbmod.engine)

from app import main  # noqa: E402

main.engine = dbmod.engine

DEV = {"X-Device-Id": "abcdef0123456789"}
OTHER = {"X-Device-Id": "ffffffff00000000"}


@pytest.fixture()
def client():
    dbmod.Base.metadata.drop_all(dbmod.engine)
    with TestClient(main.app) as c:
        yield c


def report(rid: str, date: str, hb: float, status: str = "normal"):
    return {
        "id": rid,
        "title": "CBC",
        "taken_at": date,
        "raw_text": "Haemoglobin ...",
        "results": [
            {"key": "hemoglobin", "name": "Haemoglobin", "value": hb, "unit": "g/dL",
             "low": 12, "high": 17.5, "status": status},
            {"key": "glucose_fasting", "name": "Fasting glucose", "value": 130, "unit": "mg/dL",
             "low": 70, "high": 99, "status": "high"},
        ],
    }


def test_health(client):
    assert client.get("/health").json()["status"] == "ok"


def test_requires_device_id(client):
    assert client.get("/reports").status_code == 400


def test_upsert_list_get_delete(client):
    r = client.put("/reports/r1", json=report("r1", "2026-01-10T00:00:00Z", 11.0, "low"), headers=DEV)
    assert r.status_code == 200, r.text
    assert len(r.json()["results"]) == 2

    # Upsert replaces results rather than duplicating them.
    client.put("/reports/r1", json=report("r1", "2026-01-10T00:00:00Z", 11.5, "low"), headers=DEV)
    got = client.get("/reports/r1", headers=DEV).json()
    assert len(got["results"]) == 2
    assert got["results"][0]["value"] == 11.5

    assert len(client.get("/reports", headers=DEV).json()) == 1
    assert client.get("/reports", headers=OTHER).json() == []
    assert client.get("/reports/r1", headers=OTHER).status_code == 404
    assert client.put("/reports/r1", json=report("r1", "2026-01-10T00:00:00Z", 1), headers=OTHER).status_code == 404

    assert client.delete("/reports/r1", headers=DEV).status_code == 204
    assert client.get("/reports/r1", headers=DEV).status_code == 404


def test_path_body_mismatch(client):
    assert client.put("/reports/x", json=report("y", "2026-01-01T00:00:00Z", 13), headers=DEV).status_code == 400


def test_trend(client):
    for i, (date, hb) in enumerate([("2026-03-01", 11.0), ("2026-01-01", 10.0), ("2026-05-01", 12.5)]):
        client.put(f"/reports/r{i}", json=report(f"r{i}", f"{date}T00:00:00Z", hb), headers=DEV)
    t = client.get("/trends/hemoglobin", headers=DEV).json()
    assert [p["value"] for p in t["points"]] == [10.0, 11.0, 12.5]
    assert t["direction"] == "up"
    assert t["name"] == "Haemoglobin"
    assert client.get("/trends/tsh", headers=DEV).json()["direction"] == "n/a"


def test_summarize_falls_back_to_rules(client):
    body = {"results": report("a", "2026-01-01T00:00:00Z", 10, "low")["results"]}
    r = client.post("/summarize", json=body, headers=DEV).json()
    assert r["source"] == "rules"
    assert "Haemoglobin is low" in r["summary"]
    assert "Fasting glucose is high" in r["summary"]


def test_ocr_rejects_non_image(client):
    r = client.post("/ocr", files={"file": ("x.png", b"not an image", "image/png")}, headers=DEV)
    assert r.status_code in (400, 503)


def test_ocr_image(client):
    buf = io.BytesIO()
    Image.new("RGB", (200, 80), "white").save(buf, format="PNG")
    r = client.post("/ocr", files={"file": ("x.png", buf.getvalue(), "image/png")}, headers=DEV)
    # 200 when the tesseract program is installed (Docker image), 503 otherwise.
    assert r.status_code in (200, 503)
