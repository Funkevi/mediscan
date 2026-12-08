import os
from contextlib import asynccontextmanager
from typing import Annotated

from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, Response, UploadFile
from fastapi.concurrency import run_in_threadpool
from fastapi.middleware.cors import CORSMiddleware
from PIL import UnidentifiedImageError
from sqlalchemy import select
from sqlalchemy.orm import Session, selectinload

from . import bone, dental, models, schemas, summarizer, xray
from .db import Base, engine, get_db
from .ocr import OcrNotAvailable, image_to_text

MAX_UPLOAD = 10 * 1024 * 1024


@asynccontextmanager
async def lifespan(_: FastAPI):
    Base.metadata.create_all(bind=engine)
    yield


app = FastAPI(
    title="MediScan API",
    version="1.0.0",
    description="History, trends, LLM summaries and fallback OCR for the MediScan app.",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=[o.strip() for o in os.getenv("CORS_ORIGINS", "*").split(",")],
    allow_methods=["*"],
    allow_headers=["*"],
)

Db = Annotated[Session, Depends(get_db)]


def device_id(x_device_id: Annotated[str | None, Header()] = None) -> str:
    """Each install sends a random device id; history is scoped to it."""
    if not x_device_id or not (8 <= len(x_device_id) <= 64) or not x_device_id.isalnum():
        raise HTTPException(400, "Missing or invalid X-Device-Id header")
    return x_device_id


Device = Annotated[str, Depends(device_id)]


@app.get("/health")
def health():
    return {"status": "ok", "llm": bool(summarizer.OLLAMA_URL), "xray": xray.available(), "dental": dental.available(), "bone": bone.available()}


@app.put("/reports/{report_id}", response_model=schemas.ReportOut)
def upsert_report(report_id: str, body: schemas.ReportIn, db: Db, device: Device):
    if body.id != report_id:
        raise HTTPException(400, "Report id in path and body differ")
    report = db.get(models.Report, report_id)
    if report is not None and report.device_id != device:
        raise HTTPException(404, "Report not found")
    if report is None:
        report = models.Report(id=report_id, device_id=device)
        db.add(report)
    report.title = body.title
    report.taken_at = body.taken_at
    report.raw_text = body.raw_text
    report.ai_summary = body.ai_summary
    report.results = [models.Result(**r.model_dump()) for r in body.results]
    db.commit()
    db.refresh(report)
    return report


@app.get("/reports", response_model=list[schemas.ReportOut])
def list_reports(db: Db, device: Device, limit: int = 100, offset: int = 0):
    q = (
        select(models.Report)
        .where(models.Report.device_id == device)
        .options(selectinload(models.Report.results))
        .order_by(models.Report.taken_at.desc())
        .limit(min(limit, 500))
        .offset(offset)
    )
    return db.scalars(q).all()


def _get_owned(db: Session, report_id: str, device: str) -> models.Report:
    report = db.get(models.Report, report_id)
    if report is None or report.device_id != device:
        raise HTTPException(404, "Report not found")
    return report


@app.get("/reports/{report_id}", response_model=schemas.ReportOut)
def get_report(report_id: str, db: Db, device: Device):
    return _get_owned(db, report_id, device)


@app.delete("/reports/{report_id}", status_code=204)
def delete_report(report_id: str, db: Db, device: Device):
    db.delete(_get_owned(db, report_id, device))
    db.commit()
    return Response(status_code=204)


@app.get("/trends/{key}", response_model=schemas.Trend)
def trend(key: str, db: Db, device: Device):
    q = (
        select(models.Result, models.Report.taken_at, models.Report.id)
        .join(models.Report)
        .where(models.Report.device_id == device, models.Result.key == key)
        .order_by(models.Report.taken_at)
    )
    points = [
        schemas.TrendPoint(
            taken_at=taken_at, report_id=rid, value=r.value, unit=r.unit,
            low=r.low, high=r.high, status=r.status,
        )
        for r, taken_at, rid in db.execute(q).all()
    ]
    direction = "n/a"
    if len(points) >= 2:
        first, last = points[0].value, points[-1].value
        change = (last - first) / abs(first) if first else 0
        direction = "up" if change > 0.05 else "down" if change < -0.05 else "flat"
    name = None
    if points:
        name = db.scalar(select(models.Result.name).where(models.Result.key == key).limit(1))
    return schemas.Trend(key=key, name=name, points=points, direction=direction)


@app.post("/summarize", response_model=schemas.SummarizeOut)
async def summarize(body: schemas.SummarizeIn, _: Device):
    text, source = await summarizer.summarize(body.results)
    return schemas.SummarizeOut(summary=text, source=source)


@app.post("/ocr", response_model=schemas.OcrOut)
async def ocr(_: Device, file: UploadFile = File(...)):
    data = await file.read(MAX_UPLOAD + 1)
    if len(data) > MAX_UPLOAD:
        raise HTTPException(413, "Image is larger than 10 MB")
    try:
        text = await run_in_threadpool(image_to_text, data)
    except OcrNotAvailable as exc:
        raise HTTPException(503, f"OCR is not available: {exc}")
    except (UnidentifiedImageError, OSError):
        raise HTTPException(400, "The file is not a readable image")
    return schemas.OcrOut(text=text, engine="tesseract")


XRAY_DISCLAIMER = (
    "Screening by an open research model (TorchXRayVision). It can miss problems and flag ones that are "
    "not there, and it only understands chest X-rays. It is not a diagnosis: a radiologist or doctor must "
    "read the X-ray."
)
DENTAL_DISCLAIMER = (
    "Screening hints from an open research model (Liodon AI YOLO11-N, about 60% precision and recall). It "
    "misses some decay and can mark healthy teeth. Only a dentist can diagnose: please book a check-up."
)
BONE_DISCLAIMER = (
    "An experimental open model trained on the public FracAtlas dataset (hand, leg, hip and shoulder X-rays). "
    "On X-rays from other hospitals it misses many fractures, especially wrist and small ones, and can flag "
    "healthy bones. If you have pain, swelling or cannot use the limb, see a doctor whatever the result."
)


@app.post("/xray", response_model=schemas.XrayOut)
async def analyse_xray(_: Device, file: UploadFile = File(...), body_part: str = Form("chest")):
    if body_part not in ("chest", "dental", "bone"):
        raise HTTPException(400, "body_part must be chest, dental or bone")
    data = await file.read(MAX_UPLOAD + 1)
    if len(data) > MAX_UPLOAD:
        raise HTTPException(413, "Image is larger than 10 MB")
    try:
        img = xray.open_image(data)
        if body_part == "dental":
            res = await run_in_threadpool(dental.analyse, img)
            findings, boxes, model, note = res.findings, res.boxes, "liodon-ai dental YOLO11-N", DENTAL_DISCLAIMER
        elif body_part == "bone":
            findings = await run_in_threadpool(bone.analyse, img)
            boxes, model, note = [], bone.MODEL_NAME, BONE_DISCLAIMER
        else:
            findings = await run_in_threadpool(xray.analyse, img)
            boxes, model, note = [], xray.MODEL_NAME, XRAY_DISCLAIMER
    except (xray.XrayNotAvailable, dental.DentalNotAvailable, bone.BoneNotAvailable) as exc:
        raise HTTPException(503, str(exc))
    except (xray.NotAChestXray, dental.NotADentalXray, bone.NotABoneXray) as exc:
        raise HTTPException(422, str(exc))
    except ValueError as exc:
        raise HTTPException(400, str(exc))
    return schemas.XrayOut(
        body_part=body_part,
        model=model,
        findings=[schemas.XrayFinding(**f.__dict__) for f in findings],
        boxes=[schemas.XrayBox(**b.__dict__) for b in boxes],
        disclaimer=note,
    )
