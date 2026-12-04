# MediScan

**An offline medical lab-report reader for Android, iOS, Windows, macOS, Linux and the web.**

Photograph a blood-test report. MediScan reads the text on the device, picks out values such as haemoglobin, glucose, HbA1c and cholesterol, flags anything outside the usual range and explains each one in plain language. Your history is kept on the device and drawn as trends. An optional Python backend adds cloud history, AI summaries from a small LLM and server-side OCR.

> ⚠️ MediScan is for education only. It is not a medical device and can misread reports. Always check values against the original report and talk to a doctor.

## Features

- **On-device OCR**, with no internet needed after setup
- **Offline parser** for 24 common tests (CBC, glucose, HbA1c, lipids, kidney, liver, thyroid, vitamins, electrolytes)
  - Uses the reference range **printed on the report** when there is one, otherwise a default adult range
  - Converts units: mmol/L → mg/dL, g/L → g/dL, µmol/L → mg/dL, cells/cumm → 10³/µL, IFCC → NGSP HbA1c
  - Understands Indian number formats (`1,50,000`) and decimal commas
- **Plain-language explanations** for every value, generated offline
- **AI explanation**: an optional summary from a small LLM (Ollama, `qwen2.5:1.5b`) on the backend, with a rule-based fallback
- **History and trends**: a line chart for each test, with the usual-range band and abnormal points highlighted
- **Corrections**: fix a misread value or remove a wrong match before saving
- **Adaptive UI**: bottom navigation on phones, a side rail on desktop, tablet and web, and light and dark themes

## How OCR works on each platform

| Platform | Engine | Offline |
|---|---|---|
| Android / iOS | Google ML Kit Text Recognition (an on-device TFLite model) | ✅ |
| Web | tesseract.js (WebAssembly, runs in the browser) | ✅ after the first load of the language data |
| Windows / macOS / Linux | Local [Tesseract](https://github.com/tesseract-ocr/tesseract) if installed | ✅ |
| Any platform | Falls back to the backend `/ocr` (Tesseract in Docker) | ❌ |

**Paste text** works everywhere, for example with text copied from a PDF report.

## Architecture

```
mediscan/
├── app/                      Flutter app (all 6 platforms)
│   ├── assets/reference_ranges.json   tests, aliases, ranges, explanations
│   └── lib/
│       ├── models/           Report, LabResult, Analyte
│       ├── services/
│       │   ├── report_parser.dart     OCR text → structured results (pure Dart)
│       │   ├── explainer.dart         offline plain-language text
│       │   ├── ocr/                   ML Kit / tesseract.js / Tesseract CLI / server
│       │   ├── api_client.dart        backend client
│       │   └── app_state.dart         settings, local history, sync
│       └── screens/          scan, results, history, trends, settings
├── backend/                  FastAPI + SQLAlchemy + PostgreSQL
│   ├── app/main.py           REST API
│   ├── app/summarizer.py     Ollama LLM with rule-based fallback
│   └── app/ocr.py            Tesseract OCR
├── docker-compose.yml        Postgres + API (+ optional Ollama)
└── .github/workflows/ci.yml  tests + builds for every platform
```

The phone is the source of truth. Reports are saved locally first and synced to the server only if you turn sync on.

## Running the app

Requires [Flutter](https://docs.flutter.dev/get-started/install) 3.44 or newer (Dart 3.12).

```bash
cd app
flutter pub get
flutter run -d chrome        # web
flutter run -d windows       # Windows (enable Developer Mode first)
flutter run -d macos         # macOS
flutter run -d linux         # Linux
flutter run                  # a connected Android / iOS device
```

Release builds: `flutter build apk | ios | web | windows | macos | linux`.

**Desktop OCR:** install Tesseract so that desktop works offline:
- Windows: `winget install UB-Mannheim.TesseractOCR`
- macOS: `brew install tesseract`
- Linux: `sudo apt install tesseract-ocr`

**iOS:** ML Kit needs iOS 15.5 or newer, which is already set in `ios/Podfile`.

## Running the backend

```bash
cp .env.example .env
docker compose up -d --build              # API on http://localhost:8000, docs at /docs
# optional LLM:
docker compose --profile llm up -d
docker compose exec ollama ollama pull qwen2.5:1.5b
# then set OLLAMA_URL=http://ollama:11434 in .env and: docker compose up -d api
```

In the app, open **Settings**, enter the server URL (for example `http://192.168.1.20:8000` from a phone on the same Wi-Fi), tap **Save and test**, and turn on sync.

Without Docker:

```bash
cd backend
python -m venv .venv && . .venv/bin/activate   # Windows: .venv\Scripts\activate
pip install -r requirements-dev.txt
uvicorn app.main:app --reload                  # uses SQLite by default
pytest -q
```

### API

Every call except `/health` needs an `X-Device-Id` header. History is kept separate for each device.

| Method | Path | Purpose |
|---|---|---|
| GET | `/health` | status and whether the LLM is configured |
| PUT | `/reports/{id}` | create or replace a report |
| GET | `/reports` | list this device's reports |
| GET / DELETE | `/reports/{id}` | read or delete one report |
| GET | `/trends/{key}` | time series for a test (e.g. `hemoglobin`) with its direction |
| POST | `/summarize` | plain-language summary (LLM or rules) |
| POST | `/ocr` | image → text (Tesseract) |

## Tests

```bash
cd app && flutter test       # parser, unit conversion, explainer, widget flow
cd backend && pytest -q      # API, ownership, trends, summaries, OCR
```

## Limits

- The parser is rule-based and tuned for common English-language report layouts. Unusual layouts may need manual corrections.
- The default ranges are general adult ranges and are not adjusted for sex, age or pregnancy. A range printed on the report always wins.
- The device id is not authentication. Add real accounts (for example OAuth) before hosting this publicly with real patient data.

## License

MIT
