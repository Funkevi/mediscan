from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field

Status = Literal["low", "normal", "high"]


class ResultIn(BaseModel):
    key: str = Field(max_length=64)
    name: str = Field(max_length=120)
    value: float
    unit: str = Field(max_length=32)
    low: float | None = None
    high: float | None = None
    status: Status
    range_from_report: bool = False


class ResultOut(ResultIn):
    model_config = ConfigDict(from_attributes=True)


class ReportIn(BaseModel):
    id: str = Field(max_length=64)
    title: str = Field(max_length=200)
    taken_at: datetime
    results: list[ResultIn] = Field(max_length=200)
    raw_text: str = Field(default="", max_length=50_000)
    ai_summary: str | None = Field(default=None, max_length=10_000)


class ReportOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    title: str
    taken_at: datetime
    results: list[ResultOut]
    raw_text: str
    ai_summary: str | None


class TrendPoint(BaseModel):
    taken_at: datetime
    report_id: str
    value: float
    unit: str
    low: float | None
    high: float | None
    status: Status


class Trend(BaseModel):
    key: str
    name: str | None
    points: list[TrendPoint]
    direction: Literal["up", "down", "flat", "n/a"]


class SummarizeIn(BaseModel):
    results: list[ResultIn] = Field(max_length=200)


class SummarizeOut(BaseModel):
    summary: str
    source: Literal["llm", "rules"]


class OcrOut(BaseModel):
    text: str
    engine: str


class XrayFinding(BaseModel):
    key: str
    name: str
    probability: float
    level: Literal["likely", "possible", "unlikely"]
    about: str


class XrayBox(BaseModel):
    label: str
    score: float
    x: float
    y: float
    w: float
    h: float


class XrayOut(BaseModel):
    body_part: Literal["chest", "dental", "bone"] = "chest"
    model: str
    findings: list[XrayFinding]
    boxes: list[XrayBox] = []
    disclaimer: str
