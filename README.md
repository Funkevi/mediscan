<div align="center">

# 🩺 MediScan

### Read your lab report on your own device, in plain language.

Photograph a blood-test report. MediScan reads it **on your device**, finds the values that matter, flags anything outside the usual range and explains each one in plain words.
One Flutter codebase runs on **Android, iOS, Windows, macOS, Linux and the web**.

[![CI](https://github.com/Funkevi/mediscan/actions/workflows/ci.yml/badge.svg)](https://github.com/Funkevi/mediscan/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-teal.svg)](LICENSE)
![Flutter](https://img.shields.io/badge/Flutter-3.44-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12-0175C2?logo=dart&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-0.115-009688?logo=fastapi&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-16-4169E1?logo=postgresql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-ready-2496ED?logo=docker&logoColor=white)

![Platforms](https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20Web%20%7C%20Windows%20%7C%20macOS%20%7C%20Linux-555)

<img src="docs/screenshots/mobile-showcase.png" alt="MediScan on a phone: scan screen, results with flagged values, and a haemoglobin trend chart" width="900">

</div>

> [!IMPORTANT]
> MediScan is an educational project. **It is not a medical device** and it can misread reports. Always check values against the original report and discuss your results with a qualified doctor.

---

## Contents

- [Why MediScan](#why-mediscan)
- [Features](#features)
- [Screenshots](#screenshots)
- [How it works](#how-it-works)
- [Platform support](#platform-support)
- [Tech stack](#tech-stack)
- [Getting started](#getting-started)
- [Configuration](#configuration)
- [API reference](#api-reference)
- [Supported tests](#supported-tests)
- [Project structure](#project-structure)
- [Testing and CI](#testing-and-ci)
- [Privacy and security](#privacy-and-security)
- [Limitations](#limitations)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

---

## Why MediScan

Lab reports are dense tables of abbreviations, units and reference ranges. Most people see `Hb 11.2 g/dL (13.0 – 17.0)` and are left to search the web for what it means.

MediScan turns that table into something you can understand:

- **What was measured:** "Haemoglobin: the protein in red blood cells that carries oxygen."
- **Whether it is normal:** **Low**, below the range printed on *your* report.
- **What that usually means:** common causes, in one or two plain sentences.
- **How it is changing:** a chart across all your past reports.

It does all of this **offline**. Health data is sensitive, so the core pipeline never needs a network connection.

---

## Features

| | |
|---|---|
| 📷 **Scan or import** | Upload a **PDF** or image, take a photo, or paste text. Text PDFs are read directly; scanned PDFs are OCR'd page by page |
| 🔒 **On-device OCR** | ML Kit on phones, tesseract.js in the browser and Tesseract on desktop, so nothing leaves the device |
| 🧠 **Smart parser** | Recognises **57 common tests** under more than 200 names and abbreviations (`Hb`, `HGB`, `Haemoglobin`, `WCC`, …). Reads two-column reports, results that wrap onto the next line, and skips the explanatory paragraphs printed in lab PDFs |
| 📏 **Uses your lab's range** | Reads the reference range printed on the report (`13.0 - 17.0`, `< 200`, `> 40`) and falls back to standard adult ranges |
| 🔁 **Unit conversion** | mmol/L → mg/dL, g/L → g/dL, µmol/L → mg/dL, nmol/L and pmol/L for vitamins and thyroid hormones, L/L → % haematocrit, cells/cumm and lakh → ×10³/µL, IFCC → NGSP HbA1c |
| 🇮🇳 **Number formats** | Handles Indian lakh grouping (`1,50,000`) and decimal commas (`13,5`) |
| 🚦 **Clear flags** | Every value is marked **Low / Normal / High**, colour-coded and accessible in light and dark themes |
| 💬 **Plain-language explanations** | An offline explanation for every value, plus a summary of the whole report |
| ✨ **AI explanation** *(optional)* | A friendly overview written by a small local LLM (Ollama, `qwen2.5:1.5b`), with a rule-based fallback |
| ✏️ **Corrections** | Fix a misread value or remove a wrong match before saving |
| 📈 **History and trends** | Every report is saved on the device, with a trend chart for each test that shades the normal range |
| ☁️ **Optional sync** | Two-way sync with a self-hosted FastAPI + PostgreSQL server |
| 🩻 **Chest X-ray screening** *(optional, server)* | An open research model ([TorchXRayVision](https://github.com/mlmed/torchxrayvision)) checks a chest X-ray for **18 findings** (pneumonia, fluid, enlarged heart, collapsed lung, nodules, fractures and more) and explains each in plain words. A screening aid, not a diagnosis |
| 🦷 **Dental X-ray check** *(optional, server)* | On a panoramic dental X-ray (OPG), an open model ([Liodon AI YOLO11-N](https://huggingface.co/liodon-ai/dental-panoramic-detector)) marks possible **decay, root-tip infection and impacted teeth**, drawn as coloured boxes on the image |
| 🦴 **Bone fracture check** *(optional, server, experimental)* | An open model ([FracAtlas ConvNeXt-Tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny), MIT, trained end to end on [FracAtlas](https://doi.org/10.6084/m9.figshare.22363012)) estimates whether a **hand, leg, hip or shoulder** X-ray shows a fracture. When it is less than 80 % sure either way it answers *unclear, get it checked* instead of guessing. *Tested by MediScan on X-rays from hospitals it never saw: AUC 0.69 on 2,000 children's wrist X-rays (GRAZPEDWRI-DX) and 0.67 on 800 other images (its own test set: 0.92). On 8 Wikimedia Commons X-rays it found the ankle, hip and tibia fractures and cleared the normal hand and knee, but missed a finger avulsion and a displaced wrist fracture, and called a dislocated shoulder a fracture. A negative result never rules a fracture out* |
| 📝 **Scan report explainer** | Paste or upload any radiology report (X-ray, CT, MRI, ultrasound, any body part). 96 common terms are explained in plain words and sorted into *needs prompt attention*, *discuss with your doctor*, *usually minor* and *reassuring*; negations such as "no fracture" or "no effusion, consolidation or pneumothorax" are recognised, and the history and technique sections are not mistaken for findings. Runs on the device |
| 💊 **Medicine guide** | 45 common medicines offline (uses, how to take, side effects, when to get help, lab results they change), searchable by brand name. Anything else is looked up in the US FDA's official labels via [openFDA](https://open.fda.gov) |
| 🔗 **Results ↔ medicines** | Each lab result lists medicines that can change it, e.g. metformin → vitamin B12 |
| 🪟 **Premium glass design** | Frosted-glass cards, gradient accents and the [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans) font. Light, dark or system theme. A floating dock on phones; a side rail and two-column layouts on desktop and web |

---

## Screenshots

<table>
<tr>
<td width="50%"><img src="docs/screenshots/desktop-results.png" alt="Results screen on desktop with summary, AI explanation and an expanded haemoglobin explanation"><br><sub><b>Results</b>: summary, AI explanation and a per-test explanation</sub></td>
<td width="50%"><img src="docs/screenshots/desktop-trends.png" alt="Trends screen on desktop showing haemoglobin falling over four reports"><br><sub><b>Trends</b>: values over time, with the normal range shaded</sub></td>
</tr>
<tr>
<td width="50%"><img src="docs/screenshots/desktop-scan.png" alt="Scan screen on desktop"><br><sub><b>Scan</b>: camera, image picker or pasted text</sub></td>
<td width="50%"><img src="docs/screenshots/desktop-history.png" alt="History screen on desktop"><br><sub><b>History</b>: every saved report, stored on the device</sub></td>
</tr>
</table>

<sub>Screenshots are from the web build with sample data. The phone screenshots use the light theme and the desktop ones the dark theme.</sub>

---

## How it works

```mermaid
flowchart LR
    A[📷 Photo / image / pasted text] --> B{On-device OCR}
    B -->|Android / iOS| B1[ML Kit<br/>TFLite model]
    B -->|Web| B2[tesseract.js<br/>WebAssembly]
    B -->|Desktop| B3[Tesseract CLI]
    B -.->|no local engine| B4[Server /ocr]
    B1 & B2 & B3 & B4 --> C[Rebuild table rows<br/>from text positions]
    C --> D[ReportParser<br/>aliases · values · ranges · units]
    D --> E[Flag Low / Normal / High]
    E --> F[Explainer<br/>offline plain language]
    F --> G[(Local history<br/>on device)]
    G --> H[📈 Trends]
    G -.->|optional sync| S[(FastAPI + PostgreSQL)]
    E -.->|optional| L[🤖 LLM summary<br/>Ollama]
```

**Solid lines** run entirely on the device. **Dotted lines** are optional and need the backend.

### The parser, step by step

Take one line of OCR output:

```text
Platelet Count              1,50,000 /cumm      150000 - 410000
```

1. **Find the test.** It matches the longest known alias (`platelet count` → *Platelets*). Matching the longest alias first stops `Hb` from matching inside `HbA1c`, and `cholesterol` from matching inside `HDL cholesterol`.
2. **Read the value.** It takes the first number after the name. Lakh grouping `1,50,000` becomes `150000`, and text in brackets such as `(25-OH)` is ignored.
3. **Read the printed range.** It looks for `150000 - 410000`, `< 200` or `> 40` after the value.
4. **Convert units.** `cells/cumm` becomes ×10³/µL: the value becomes `150` and the range becomes `150 – 410`.
5. **Sanity-check the range.** A printed range is kept only if it is well-formed and close in scale to the value. Otherwise the default adult range is used.
6. **Flag it.** `150` is within `150 – 410`, so it is **Normal**.

Lines containing `ratio` (for example `LDL/HDL Ratio`) are skipped so they are never mistaken for the cholesterol values. On phones, ML Kit returns text in column blocks, so MediScan first **rebuilds the table rows** by grouping text lines with similar vertical positions.

---

## Platform support

| Platform | OCR engine | Works offline | Camera | Status |
|---|---|:---:|:---:|---|
| **Android** | Google ML Kit Text Recognition (on-device TFLite model) | ✅ | ✅ | Built in CI |
| **iOS** (15.5+) | Google ML Kit Text Recognition | ✅ | ✅ | Built in CI (unsigned) |
| **Web** | tesseract.js (WebAssembly, in the browser) | ✅* | ✅ (mobile browsers) | Built in CI |
| **Windows** | Local Tesseract | ✅ | — | Built in CI |
| **macOS** | Local Tesseract | ✅ | — | Built in CI |
| **Linux** | Local Tesseract | ✅ | — | Built in CI |

\* The web build downloads the tesseract.js engine and English language data on first use; the browser caches them after that.
Any platform without a local engine falls back to the server's `/ocr` endpoint, if a server is configured. **Paste text** works everywhere.

---

## Tech stack

**App:** Flutter 3.44 · Dart 3.12 · Material 3 · `google_mlkit_text_recognition` · `image_picker` · `fl_chart` · `shared_preferences` · `http` · tesseract.js through `dart:js_interop`

**Backend:** Python 3.12 · FastAPI · SQLAlchemy 2 · Pydantic 2 · PostgreSQL 16 · Tesseract (`pytesseract`, Pillow) · Ollama (optional LLM) · Uvicorn

**Infrastructure:** Docker and Docker Compose · GitHub Actions (tests plus release builds for all 6 platforms)

---

## Getting started

### Prerequisites

| Tool | Needed for | Version |
|---|---|---|
| [Flutter](https://docs.flutter.dev/get-started/install) | the app | 3.44+ |
| [Docker](https://docs.docker.com/get-docker/) | the backend *(optional)* | 24+ |
| Python | the backend without Docker *(optional)* | 3.12+ |
| [Tesseract](https://github.com/tesseract-ocr/tesseract) | offline OCR on desktop *(optional)* | 5.x |

Platform toolchains: Android Studio for Android; Xcode for iOS and macOS; Visual Studio 2022 with *Desktop development with C++* for Windows; `clang cmake ninja-build libgtk-3-dev` for Linux. Run `flutter doctor` to check your setup.

### 1. Clone

```bash
git clone https://github.com/Funkevi/mediscan.git
cd mediscan
```

### 2. Run the app

```bash
cd app
flutter pub get

flutter run -d chrome     # Web
flutter run -d windows    # Windows
flutter run -d macos      # macOS
flutter run -d linux      # Linux
flutter run               # connected Android or iOS device / emulator
```

> [!TIP]
> On **Windows**, turn on *Developer Mode* first (`start ms-settings:developers`). Flutter needs it to create symlinks for plugins.

**Release builds**

```bash
flutter build apk --release          # Android  → build/app/outputs/flutter-apk/
flutter build ios --release          # iOS      (needs signing in Xcode)
flutter build web --release          # Web      → build/web/
flutter build windows --release      # Windows  → build/windows/x64/runner/Release/
flutter build macos --release        # macOS    → build/macos/Build/Products/Release/
flutter build linux --release        # Linux    → build/linux/x64/release/bundle/
```

Every push to `main` also builds all six platforms in GitHub Actions. Download the results from the **Artifacts** section of a [CI run](https://github.com/Funkevi/mediscan/actions).

**Offline OCR on desktop:** install Tesseract and MediScan finds it automatically:

```bash
winget install UB-Mannheim.TesseractOCR   # Windows
brew install tesseract                    # macOS
sudo apt install tesseract-ocr            # Debian / Ubuntu
```

### 3. Run the backend *(optional)*

The backend adds cloud history, server-side trends, AI summaries and fallback OCR. The app is fully usable without it.

**With Docker (recommended)**

```bash
cp .env.example .env              # then set POSTGRES_PASSWORD
docker compose up -d --build
```

- API: <http://localhost:8000>
- Interactive docs (Swagger): <http://localhost:8000/docs>

**Add the AI summary (local LLM)**

```bash
docker compose --profile llm up -d
docker compose exec ollama ollama pull qwen2.5:1.5b
# in .env:  OLLAMA_URL=http://ollama:11434
docker compose up -d api
```

**Add X-ray screening (chest, teeth, bones)**

```bash
WITH_XRAY=true docker compose up -d --build api   # installs CPU PyTorch, TorchXRayVision and ONNX Runtime (~750 MB)
```

The chest model weights (~28 MB) download on the first X-ray, and the dental model (~10 MB) on the first dental X-ray; all are kept in the `models` volume. The bone fracture model (~111 MB) downloads on the first bone X-ray, pinned to one version and checked against its SHA-256. Without Docker: `pip install -r requirements-xray.txt`. 16-bit PNG X-rays are supported (they are scaled, not clipped). The X-ray checks take about a second per image on a laptop CPU.

**Without Docker**

```bash
cd backend
python -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements-dev.txt
uvicorn app.main:app --reload      # uses SQLite (./mediscan.db) by default
```

### 4. Connect the app to the server

In the app, open **Settings**:

1. Enter the server URL, for example `http://localhost:8000`, or `http://192.168.1.20:8000` from a phone on the same Wi-Fi.
2. Tap **Save and test**. It should say *Connected*.
3. Turn on **Sync saved reports to the server**. Existing reports are uploaded straight away.

---

## Configuration

Backend environment variables (set them in `.env` when using Docker Compose):

| Variable | Default | Description |
|---|---|---|
| `DATABASE_URL` | `sqlite:///./mediscan.db` | SQLAlchemy URL. Compose sets the PostgreSQL URL for you |
| `POSTGRES_PASSWORD` | `mediscan` | Database password used by Compose. **Change it** |
| `OLLAMA_URL` | *(empty)* | Ollama base URL. If empty, summaries are rule-based |
| `OLLAMA_MODEL` | `qwen2.5:1.5b` | Any Ollama chat model |
| `LLM_TIMEOUT` | `60` | Seconds to wait for the LLM before falling back to rules |
| `CORS_ORIGINS` | `*` | Comma-separated allowed origins for the web app |
| `WITH_XRAY` | `false` | Docker build arg: install the optional chest X-ray model |
| `XRAY_MODEL` | `densenet121-res224-all` | TorchXRayVision weights to use |
| `XRAY_CACHE_DIR` | `~/.torchxrayvision` | Where chest model weights are stored (`/srv/models` in Docker) |
| `MEDISCAN_MODEL_DIR` | `~/.mediscan/models` | Where the dental model is downloaded |
| `XRAY_TORCH_THREADS` | *(PyTorch default)* | CPU threads for the X-ray models |

To support more tests or change the explanations, edit [`app/assets/reference_ranges.json`](app/assets/reference_ranges.json). Each entry holds a test's key, name, unit, `low`/`high`, aliases and the plain-language text.

---

## API reference

Every endpoint except `/health` needs an `X-Device-Id` header (8–64 alphanumeric characters). Data is kept separate for each device. Full OpenAPI docs are served at `/docs`.

| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/health` | Service status, and whether an LLM and the X-ray model are available |
| `PUT` | `/reports/{id}` | Create or replace a report (idempotent upsert) |
| `GET` | `/reports` | List this device's reports, newest first (`limit`, `offset`) |
| `GET` | `/reports/{id}` | Get one report |
| `DELETE` | `/reports/{id}` | Delete a report |
| `GET` | `/trends/{key}` | Time series for one test, plus a trend `direction` (`up` / `down` / `flat`) |
| `POST` | `/summarize` | Plain-language summary of a list of results (`source`: `llm` or `rules`) |
| `POST` | `/ocr` | Multipart image upload → extracted text (max 10 MB) |
| `POST` | `/xray` | Multipart X-ray image plus a `body_part` field (`chest`, `dental` or `bone`) → findings with a score and `level` (`likely` / `possible` / `unlikely`), and for dental X-rays the marked `boxes`. `422` if the image does not look like that kind of X-ray (a colour photo, or a different body part: the message names the check to use instead), `503` if the model is not installed |

<details>
<summary><b>Example: get a summary</b></summary>

```bash
curl -X POST http://localhost:8000/summarize \
  -H "Content-Type: application/json" \
  -H "X-Device-Id: demo0device0123" \
  -d '{"results":[{"key":"hemoglobin","name":"Haemoglobin","value":11.2,"unit":"g/dL","low":13,"high":17,"status":"low"}]}'
```

```json
{
  "summary": "1 of 1 values are outside the usual range: Haemoglobin is low (11.2 g/dL). One result on its own is rarely a diagnosis. Please go through these with your doctor, who can compare them with your symptoms and history.",
  "source": "rules"
}
```
</details>

<details>
<summary><b>Example: haemoglobin trend</b></summary>

```bash
curl http://localhost:8000/trends/hemoglobin -H "X-Device-Id: demo0device0123"
```

```json
{
  "key": "hemoglobin",
  "name": "Haemoglobin",
  "direction": "down",
  "points": [
    { "taken_at": "2026-04-10T00:00:00", "value": 13.6, "unit": "g/dL", "low": 13, "high": 17, "status": "normal", "report_id": "r1" },
    { "taken_at": "2026-08-02T00:00:00", "value": 12.4, "unit": "g/dL", "low": 13, "high": 17, "status": "low", "report_id": "r2" }
  ]
}
```
</details>

---

## Supported tests

| Group | Tests |
|---|---|
| **Complete blood count** | Haemoglobin · Haematocrit (PCV) · Red blood cells · White blood cells (TLC) · Platelets · MCV · MCH · MCHC · RDW · MPV · ESR |
| **White cell types** | Neutrophils · Lymphocytes · Monocytes · Eosinophils · Basophils (%) |
| **Diabetes** | Fasting glucose · After-meal (PP) glucose · Random glucose · HbA1c |
| **Lipid profile** | Total cholesterol · LDL · HDL · VLDL · Triglycerides |
| **Kidney** | Creatinine · eGFR · Urea · Blood urea nitrogen · Uric acid |
| **Liver** | ALT (SGPT) · AST (SGOT) · ALP · GGT · Total and direct bilirubin · Albumin · Total protein |
| **Thyroid** | TSH · Free T4 · Free T3 · Total T4 · Total T3 |
| **Vitamins and iron** | Vitamin D · Vitamin B12 · Folate · Ferritin · Iron · TIBC |
| **Electrolytes and minerals** | Sodium · Potassium · Chloride · Bicarbonate · Calcium · Magnesium · Phosphorus |
| **Inflammation** | CRP |

Default ranges are general adult values. A range printed on the report takes priority, except tiered ranges such as *Deficiency < 20 / Sufficiency 30 – 100*, which list cut-offs rather than a normal range. Look-alikes are ignored on purpose: urine creatinine, microalbumin, non-HDL cholesterol, absolute cell counts, band neutrophils, UIBC and estimated average glucose are not read as the blood tests they resemble.

---

## Project structure

```text
mediscan/
├── app/                                  # Flutter app (Android, iOS, web, Windows, macOS, Linux)
│   ├── assets/reference_ranges.json      # tests, aliases, ranges and explanations
│   ├── lib/
│   │   ├── main.dart                     # app entry and theming
│   │   ├── models/models.dart            # Report, LabResult, Analyte
│   │   ├── services/
│   │   │   ├── report_parser.dart        # OCR text → structured results (pure Dart)
│   │   │   ├── explainer.dart            # offline plain-language explanations
│   │   │   ├── ocr/
│   │   │   │   ├── ocr_service.dart      # picks an engine, falls back to the server
│   │   │   │   ├── ocr_local_io.dart     # ML Kit (mobile) / Tesseract CLI (desktop)
│   │   │   │   └── ocr_local_web.dart    # tesseract.js via dart:js_interop
│   │   │   ├── api_client.dart           # backend client
│   │   │   ├── app_state.dart            # settings, local history, sync
│   │   │   └── reference_db.dart         # loads the reference table
│   │   ├── screens/                      # scan, results, history, trends, settings
│   │   └── widgets/app_scope.dart        # state scope, status chips, layout helpers
│   └── test/                             # parser and widget tests
├── backend/                              # FastAPI service
│   ├── app/
│   │   ├── main.py                       # routes
│   │   ├── models.py                     # SQLAlchemy models (reports, results)
│   │   ├── schemas.py                    # Pydantic request/response models
│   │   ├── summarizer.py                 # Ollama LLM with rule-based fallback
│   │   ├── ocr.py                        # Tesseract OCR
│   │   └── db.py                         # engine and session
│   ├── tests/test_api.py
│   └── Dockerfile
├── docs/screenshots/
├── docker-compose.yml                    # PostgreSQL + API (+ optional Ollama)
└── .github/workflows/ci.yml              # tests and multi-platform builds
```

**Design choices**

- **Local-first.** Reports are written to the device before any network call. Sync is optional, best-effort and two-way.
- **The parser is pure Dart.** It has no I/O and no platform code, so it runs the same everywhere and is easy to unit-test.
- **OCR engines are swapped at compile time** with conditional imports (`dart.library.js_interop`), so the web build never pulls in native plugins.
- **The LLM is optional and never in the critical path.** If it is missing, slow or failing, the app falls back to deterministic text.

---

## Testing and CI

```bash
# App: parser, unit conversion, explainer, JSON round-trip and a full widget flow
cd app && flutter analyze && flutter test

# Backend: CRUD, per-device isolation, upserts, trends, summaries and OCR
cd backend && pytest -q
```

On every push and pull request, [GitHub Actions](.github/workflows/ci.yml) runs:

| Job | What it does |
|---|---|
| `backend` | `pytest` with Tesseract installed |
| `app-test` | `flutter analyze` and `flutter test` |
| `build` | Release builds for **APK · iOS · Web · Windows · macOS · Linux**, uploaded as artifacts |
| `docker` | Builds the backend image |

---

## Privacy and security

- **No account and no tracking.** The app makes no network calls unless you set a server URL, with one exception: when you ask for a medicine's official label, only the medicine's name is sent to openFDA.
- **OCR runs on the device** on every platform that has a local engine.
- **You choose to sync.** Turning sync on is an explicit opt-in, and the server can be self-hosted on your own machine.
- **Data is kept per device:** the server only returns the reports of the device that sent them.
- **The backend container runs as a non-root user**, and uploads are size-limited.

> [!WARNING]
> The `X-Device-Id` header is an identifier, **not authentication**. Before you host the backend publicly with real patient data, add proper auth (for example OAuth 2 / OIDC), HTTPS, encryption at rest and an audit log, and check your local health-data rules (HIPAA, GDPR, India's DPDP Act).

---

## Limitations

- The parser is rule-based and tuned for common English-language report layouts. Handwritten, rotated or very unusual layouts may need manual corrections, which the app supports.
- The default ranges are general adult values. They are not adjusted for age, sex, pregnancy or the lab's method.
- OCR accuracy depends on photo quality. A flat, well-lit and in-focus photo works best.
- The rule-based explanations are short, general information, not medical advice.
- **X-ray screening is not a diagnosis.** The models were trained on public research datasets and can miss findings or flag ones that are not there. The chest model only understands frontal chest X-rays; the dental model only panoramic dental X-rays and is right about 6 times in 10; the bone model is experimental: on X-rays from other hospitals it misses roughly a third to a half of fractures (wrist and small fractures especially) and can call other injuries, such as a dislocation, a fracture. Other body parts, CT and MRI images are not analysed: use the scan report explainer for their written reports. Before any check runs, a small body-part classifier (chest, teeth, limb bones or other; about 93 % accurate in cross-validation, 20 of 23 on outside test images) refuses X-rays of the wrong kind and suggests the right check. It can still be fooled: a spine X-ray, for example, may pass as a bone X-ray. In testing on public images the chest model also missed an obvious lobar pneumonia, so a clear result never rules disease out. A radiologist or dentist must read every X-ray.
- The scan report explainer matches known terms in the text. It does not understand every sentence, so always read the radiologist's conclusion and ask your doctor.
- The medicine guide is general information summarised from public prescribing information. Doses and safety depend on the person: ask a doctor or pharmacist. The official labels are written for US healthcare professionals.

---

## Roadmap

- [x] PDF import with direct text extraction
- [x] Chest X-ray screening and a medicine guide
- [x] Explain radiology reports (X-ray, CT, MRI, ultrasound) in plain language
- [x] Dental panoramic and bone fracture X-ray checks
- [ ] Age- and sex-specific reference ranges
- [x] Full blood count with differential, liver, kidney, thyroid and iron panels
- [ ] Urine analysis
- [ ] More report languages (Hindi and other Indian languages)
- [ ] An on-device LLM for the AI explanation (for example Gemma via MediaPipe / LiteRT)
- [ ] Export a doctor-friendly PDF summary
- [ ] Encrypted local storage and real user accounts for sync

---

## Contributing

Contributions are welcome.

1. Fork the repo and create a branch: `git checkout -b feature/my-change`
2. Make your change, with tests:
   - New test or alias → `app/assets/reference_ranges.json` plus a case in `app/test/report_parser_test.dart`
   - Backend change → `backend/tests/test_api.py`
3. Check that `flutter analyze`, `flutter test` and `pytest` all pass.
4. Open a pull request that describes the change.

Bug reports with a **redacted** example of the OCR text that was parsed wrongly are especially helpful. Please never upload real patient data.

---

## License

The MediScan code is released under the [MIT License](LICENSE).

Third-party models, data and fonts keep their own licences:

- **Dental model:** the Liodon AI weights are CC BY-NC 4.0 (non-commercial use only) and derive from Ultralytics YOLO11 (AGPL-3.0). They are not included in this repository; the server downloads them on first use. Check that your use is allowed before deploying.
- **Bone fracture model:** [MHkhan50/fracatlas-convnext-tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny) by Muzammal Hussain, MIT licence, trained on [FracAtlas](https://doi.org/10.6084/m9.figshare.22363012) (Abedeen et al., 2023, CC BY 4.0). Downloaded on first use, not included in this repository.
- **Chest model:** [TorchXRayVision](https://github.com/mlmed/torchxrayvision) (Apache-2.0).
- **Font:** Plus Jakarta Sans, SIL Open Font License 1.1 (`app/assets/fonts/OFL.txt`).

## Acknowledgements

[Flutter](https://flutter.dev) · [Google ML Kit](https://developers.google.com/ml-kit) · [Tesseract OCR](https://github.com/tesseract-ocr/tesseract) · [tesseract.js](https://github.com/naptha/tesseract.js) · [fl_chart](https://github.com/imaNNeo/fl_chart) · [FastAPI](https://fastapi.tiangolo.com) · [TorchXRayVision](https://github.com/mlmed/torchxrayvision) · [Liodon AI](https://huggingface.co/liodon-ai) · [FracAtlas](https://doi.org/10.6084/m9.figshare.22363012) · [ONNX Runtime](https://onnxruntime.ai) · [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans) · [openFDA](https://open.fda.gov) · [pdfrx](https://github.com/espresso3389/pdfrx) · [Ollama](https://ollama.com) · [Qwen2.5](https://github.com/QwenLM/Qwen2.5)

<div align="center"><sub>Built with Flutter and FastAPI. If this helped you, consider giving it a ⭐</sub></div>
