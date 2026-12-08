<div align="center">

# 🩺 MediScan

### Understand your lab reports, scan reports and X-rays in plain language.

MediScan reads a blood-test report **on your own device**, flags anything outside the usual range and explains every value in plain words.
It also explains radiology reports, screens chest, dental and bone X-rays with open AI models, and includes a medicine guide.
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
> MediScan is an educational project. **It is not a medical device** and it does not diagnose. It can misread a report, and its X-ray models can miss problems or flag healthy images. Always check values against the original report and go through your results with a qualified doctor.

---

## Contents

- [What MediScan is for](#what-mediscan-is-for)
- [Features](#features)
- [Screenshots](#screenshots)
- [How to use MediScan](#how-to-use-mediscan)
- [Getting started](#getting-started)
- [AI models and their accuracy](#ai-models-and-their-accuracy)
- [How it works](#how-it-works)
- [Platform support](#platform-support)
- [Tech stack](#tech-stack)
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

## What MediScan is for

Medical results are written for doctors. A blood report is a dense table of abbreviations, units and reference ranges; a radiology report is a paragraph of terms like *consolidation*, *effusion* or *osteophytes*. Most people see `Hb 11.2 g/dL (13.0 – 17.0)` and are left searching the web, often between the test and the next appointment.

MediScan helps you **understand your own results before you talk to your doctor**, so you can ask better questions:

| You have… | MediScan tells you… |
|---|---|
| A **blood-test report** (photo, PDF or text) | each value, whether it is **Low / Normal / High** against the range printed on *your* report, what the test measures and what an unusual value commonly means, and how each value has changed across your past reports |
| A **radiology report** (X-ray, CT, MRI or ultrasound, any body part) | what each medical term means, sorted into *needs prompt attention*, *discuss with your doctor*, *usually minor* and *reassuring* |
| A **chest, dental or limb X-ray image** | which findings an open research model sees, with a likelihood for each, as a screening hint |
| A **medicine name** | what it is for, how to take it, side effects, when to get help, and which lab results it can change |

**Who it is for:** patients and carers who want to make sense of reports, students learning to read lab results, and developers who want a well-tested, local-first reference for medical document parsing and open medical imaging models.

**What it is not:** a diagnosis, a replacement for a doctor, or a medical device. It gives general information, and every screen says so.

**Privacy first:** lab and scan reports are read **entirely on your device**. Nothing is uploaded unless you choose to connect your own server, which is only needed for X-ray images and optional sync.

---

## Features

| | |
|---|---|
| 📷 **Scan or import** | Upload a **PDF** or image, take a photo, or paste text. Text PDFs are read directly; scanned PDFs are OCR'd page by page |
| 🔒 **On-device OCR** | ML Kit on phones, tesseract.js in the browser and Tesseract on desktop, so nothing leaves the device |
| 🧠 **Smart parser** | Recognises **57 common tests** under more than 200 names and abbreviations (`Hb`, `HGB`, `Haemoglobin`, `WCC`, …). Reads two-column reports and results that wrap onto the next line, and skips the explanatory paragraphs printed in lab PDFs |
| 📏 **Uses your lab's range** | Reads the reference range printed on the report (`13.0 - 17.0`, `< 200`, `> 40`) and falls back to standard adult ranges |
| 🔁 **Unit conversion** | mmol/L → mg/dL, g/L → g/dL, µmol/L → mg/dL, nmol/L and pmol/L for vitamins and thyroid hormones, L/L → % haematocrit, cells/cumm and lakh → ×10³/µL, IFCC → NGSP HbA1c |
| 🇮🇳 **Number formats** | Handles Indian lakh grouping (`1,50,000`) and decimal commas (`13,5`) |
| 🚦 **Clear flags** | Every value is marked **Low / Normal / High**, colour-coded and readable in light and dark themes |
| 💬 **Plain-language explanations** | An offline explanation for every value, plus a summary of the whole report |
| ✨ **AI explanation** *(optional)* | A friendly overview written by a small local LLM (Ollama, `qwen2.5:1.5b`), with a rule-based fallback |
| ✏️ **Corrections** | Fix a misread value or remove a wrong match before saving |
| 📈 **History and trends** | Every report is saved on the device, with a trend chart for each test that shades the normal range |
| 📝 **Scan report explainer** | Paste or upload any radiology report. **96 terms** are explained and sorted by urgency. Understands negations such as "no effusion, consolidation or pneumothorax", and does not mistake the history or technique sections for findings. Runs on the device |
| 🩻 **Chest X-ray screening** *(server)* | [TorchXRayVision](https://github.com/mlmed/torchxrayvision) checks a frontal chest X-ray for **18 findings** (pneumonia, fluid, enlarged heart, collapsed lung, nodules and more) |
| 🦷 **Dental X-ray check** *(server)* | On a panoramic dental X-ray, [Liodon AI YOLO11-N](https://huggingface.co/liodon-ai/dental-panoramic-detector) marks possible **decay, root-tip infection and impacted teeth** as boxes on the image |
| 🦴 **Bone fracture check** *(server, experimental)* | [FracAtlas ConvNeXt-Tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny) estimates whether a **hand, leg, hip or shoulder** X-ray shows a fracture, and says *unclear, get it checked* when it is not sure |
| 🎯 **Right X-ray, right check** *(server)* | A body-part classifier refuses an X-ray sent to the wrong check (for example a hand X-ray sent to the chest check) and names the right one; colour photos are refused too |
| 📦 **Models included** | All three X-ray models are bundled in the repository (95 MB in total), so the server works **offline** with no download on first use |
| 💊 **Medicine guide** | 45 common medicines offline (uses, how to take, side effects, when to get help), searchable by brand name. Anything else is looked up in the US FDA's official labels via [openFDA](https://open.fda.gov) |
| 🔗 **Results ↔ medicines** | Each lab result lists medicines that can change it, for example metformin → vitamin B12 |
| ☁️ **Optional sync** | Two-way sync with a self-hosted FastAPI + PostgreSQL server |
| 🪟 **Glass design** | Frosted-glass cards, gradient accents and the [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans) font. Light, dark or system theme. A floating dock on phones; a side rail and two-column layouts on desktop and web |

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

### AI models on real X-rays

These were taken with the web app talking to the local backend, using real X-rays from Wikimedia Commons (credits below). Nothing was edited: what you see is what the models returned.

<table>
<tr>
<td width="50%"><img src="docs/screenshots/desktop-xray-bone.png" alt="Bones check on an ankle X-ray with a bimalleolar fracture, result: fracture likely"><br><sub><b>Fracture model</b>: an ankle with a bimalleolar fracture is flagged as <i>Fracture likely</i></sub></td>
<td width="50%"><img src="docs/screenshots/desktop-xray-bone-normal.png" alt="Bones check on a normal hand X-ray, result: nothing clearly flagged"><br><sub><b>Fracture model</b>: a normal hand X-ray comes back with nothing flagged, and a reminder that this does not rule a fracture out</sub></td>
</tr>
<tr>
<td width="50%"><img src="docs/screenshots/desktop-xray-dental.png" alt="Teeth check on a panoramic dental X-ray, impacted tooth marked with boxes"><br><sub><b>Dental model</b>: a panoramic X-ray with an impacted upper canine; the model marks the areas it found</sub></td>
<td width="50%"><img src="docs/screenshots/desktop-xray-chest.png" alt="Chest check on a pleural effusion X-ray, pleural effusion is the top finding"><br><sub><b>Chest model</b>: pleural effusion comes out as the top finding. It also raises a few related findings, so treat the list as things to discuss, not a diagnosis</sub></td>
</tr>
<tr>
<td width="50%"><img src="docs/screenshots/desktop-xray-wrong-part.png" alt="A dental X-ray sent to the Bones check is rejected with a message to choose Teeth instead"><br><sub><b>Body-part check</b>: a dental X-ray sent to the Bones check is caught and the user is told to choose Teeth</sub></td>
<td width="50%"><img src="docs/screenshots/desktop-scan-report.png" alt="Scan report results showing the conclusion, findings to discuss and ruled-out findings"><br><sub><b>Scan report reader</b>: a written radiology report turned into findings to discuss, minor notes and what was ruled out</sub></td>
</tr>
<tr>
<td width="50%"><img src="docs/screenshots/desktop-medicines.png" alt="Medicine guide page for metformin"><br><sub><b>Medicine guide</b>: what metformin is for, side effects, warning signs and the lab results it can change</sub></td>
<td width="50%"></td>
</tr>
</table>

<sub><b>Image credits</b> (all from Wikimedia Commons): ankle, <i>X-ray of bimalleolar fracture</i> by Tellisi, Abdulkareem and Giannoudis, CC BY 4.0; hand, <i>X-ray of hand</i> by Dr. Jochen Lengerke, CC0; dental, <i>Orthopantomogram showing impacted upper canine</i> by Challiyan, CC BY-SA 4.0; chest, <i>Pleural effusion.jpg</i>, public domain. The scan report text is a made-up sample, not a real patient's report.</sub>

---

## How to use MediScan

The app opens on **Home**. The dock at the bottom (or the rail on the left, on desktop) has **Home**, **Reports**, **Trends**, **Medicines** and **Settings**. Under **More tools** on Home you will find **X-ray check** and **Scan report**.

### 1. Read a blood-test report

1. On **Home**, choose how to add the report:
   - **Upload file**: a PDF, JPG or PNG. Text PDFs are read directly; scanned pages are OCR'd.
   - **Take photo** (phones and mobile browsers): lay the report flat in good light and keep the whole table in the frame.
   - **or paste report text**: paste text copied from an email or lab portal, then press **Analyse**.
2. MediScan reads the report on your device and opens the **Results** screen:
   - **Health snapshot**: how many values are outside the usual range.
   - Each test with its value, unit, the range used and a **Low / Normal / High** flag. Tests are grouped (blood count, liver, kidney, thyroid…).
   - Tap a test for **What does this mean?**, the line read from your report, and **Medicines that can change this result**.
3. Check the values against your paper report. If something was misread, tap the test and use **Correct value** or **Remove**.
4. *(Optional, needs a server)* Under **AI explanation**, tap **Explain my report** for an overview of the whole report. It is written by the local AI model if your server runs one, and is rule-based otherwise.
5. Press **Save**. The report is stored on this device and appears under **Reports**.

> [!TIP]
> For the best OCR: a flat page, even light, no shadows, and the camera parallel to the paper. If a value is read wrongly, correct it before saving so your trends stay accurate.

### 2. Follow your results over time

1. Save two or more reports.
2. Open **Trends**: pick a test to see a chart of every value you have saved, with the usual range shaded.
3. **Reports** lists every saved report; open one to see its results again or delete it.

### 3. Understand a scan report (X-ray, CT, MRI, ultrasound)

1. On **Home**, open **Scan report**.
2. Paste the radiologist's report into the box, or press **Upload report** for a PDF or photo.
3. Press **Explain**. Each medical term found is explained in plain words and grouped into:
   - 🔴 **needs prompt attention** (for example *pneumothorax*, *fracture*)
   - 🟠 **discuss with your doctor** (for example *nodule*, *effusion*)
   - 🟡 **usually minor** (for example *degenerative changes*)
   - 🟢 **reassuring** (for example *no acute abnormality*)

   Phrases such as "no fracture" or "no effusion, consolidation or pneumothorax" are recognised as **absent** findings.

### 4. Check an X-ray image *(needs a MediScan server)*

1. Connect a server first (see [Getting started](#getting-started), steps 3 and 4).
2. On **Home**, open **X-ray check** and choose the type:
   - **Chest**: a frontal (PA or AP) chest X-ray.
   - **Teeth**: a panoramic dental X-ray (the wide, full-mouth view).
   - **Bones**: a hand, wrist, arm, leg, ankle, hip or shoulder X-ray.
   - **Other** (brain, spine, abdomen…): MediScan does not analyse these images; it points you to the scan report explainer for the written report.
3. Press **Choose image** (or **Take photo**), then **Check X-ray**.
4. Read the results:
   - Each finding has a level: **likely**, **possible** or **unlikely**. For the bone check, **possible** means *unclear, get it checked*.
   - Dental findings are drawn as coloured boxes on the image.
   - **What to do next** explains the sensible next step. **Other findings the model checked** lists what was looked for and not seen.
5. If you chose the wrong type, MediScan says so and names the right check, for example *"This looks like a chest X-ray, not an arm, leg, hip or shoulder X-ray. Choose Chest instead."*

> [!WARNING]
> X-ray results are screening hints from public research models, not a diagnosis. A clear result does **not** rule a problem out. Have every X-ray read by a radiologist or dentist, and see a doctor if you have symptoms, whatever the result.

### 5. Look up a medicine

1. Open **Medicines** and search by name or brand, for example `Dolo` or `metformin`.
2. For the 45 medicines in the offline guide you see what it is for, how to take it, common side effects, when to get help, and the lab results it can change.
3. For anything else, or for full details, press **Load official label** to fetch the US FDA label from openFDA. Only the medicine's name is sent.

### 6. Settings

- **Appearance**: System, Light or Dark.
- **Server (optional)**: enter the **Server URL** and press **Save and test**. Then turn on **Sync saved reports** to keep a copy of your reports on your own server, or press **Sync now**.
- **About** shows the reading engine used on this device and how many tests MediScan recognises.

---

## Getting started

### Prerequisites

| Tool | Needed for | Version |
|---|---|---|
| [Flutter](https://docs.flutter.dev/get-started/install) | the app | 3.44+ |
| [Docker](https://docs.docker.com/get-docker/) | the server *(optional)* | 24+ |
| Python | the server without Docker *(optional)* | 3.12+ |
| [Tesseract](https://github.com/tesseract-ocr/tesseract) | offline OCR on desktop *(optional)* | 5.x |

Platform toolchains: Android Studio for Android; Xcode for iOS and macOS; Visual Studio 2022 with *Desktop development with C++* for Windows; `clang cmake ninja-build libgtk-3-dev` for Linux. Run `flutter doctor` to check your setup.

### 1. Clone

```bash
git clone https://github.com/Funkevi/mediscan.git
cd mediscan
```

The clone is about 100 MB because the X-ray models are included (see [AI models](#ai-models-and-their-accuracy)).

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

That is all you need for lab reports, scan reports, trends and the medicine guide.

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

Every push to `main` also builds all six platforms in GitHub Actions. Download them from the **Artifacts** section of a [CI run](https://github.com/Funkevi/mediscan/actions).

**Offline OCR on desktop:** install Tesseract and MediScan finds it automatically:

```bash
winget install UB-Mannheim.TesseractOCR   # Windows
brew install tesseract                    # macOS
sudo apt install tesseract-ocr            # Debian / Ubuntu
```

### 3. Run the server *(optional)*

The server adds **X-ray checks**, sync across devices, AI summaries and fallback OCR.

**With Docker (recommended)**

```bash
cp .env.example .env                              # then set POSTGRES_PASSWORD
WITH_XRAY=true docker compose up -d --build       # leave out WITH_XRAY=true if you do not need X-ray checks
```

- API: <http://localhost:8000>
- Interactive docs (Swagger): <http://localhost:8000/docs>

`WITH_XRAY=true` installs CPU PyTorch, TorchXRayVision and ONNX Runtime (about 750 MB). The model files themselves are already in the repository, so nothing is downloaded when the first X-ray arrives. Each check takes about a second on a laptop CPU, after a one-off warm-up of 10–15 seconds.

**Without Docker**

```bash
cd backend
python -m venv .venv
source .venv/bin/activate              # Windows: .venv\Scripts\activate
pip install -r requirements-dev.txt
pip install -r requirements-xray.txt   # optional: X-ray checks
uvicorn app.main:app --reload          # uses SQLite (./mediscan.db) by default
```

**Add the AI summary (local LLM)**

```bash
docker compose --profile llm up -d
docker compose exec ollama ollama pull qwen2.5:1.5b
# in .env:  OLLAMA_URL=http://ollama:11434
docker compose up -d api
```

### 4. Connect the app to the server

In the app, open **Settings**:

1. Enter the **Server URL**, for example `http://localhost:8000`, or `http://192.168.1.20:8000` from a phone on the same Wi-Fi.
2. Press **Save and test**. It should say *Connected*.
3. *(Optional)* Turn on **Sync saved reports**. Existing reports are uploaded straight away.

**X-ray check** now works. Check `GET /health` to see which models are available:

```json
{ "status": "ok", "llm": false, "xray": true, "dental": true, "bone": true }
```

---

## AI models and their accuracy

All three models are open, run on the CPU and are **included in this repository** in [`backend/app/weights/`](backend/app/weights/README.md). The server checks each file against a pinned SHA-256 before loading it. If a file is missing or altered, it downloads the original from its publisher instead.

| Check | Model | File size | Published accuracy | Tested by MediScan on outside images |
|---|---|---|---|---|
| **Chest** | [TorchXRayVision](https://github.com/mlmed/torchxrayvision) DenseNet-121 `densenet121-res224-all`, trained on 8 public chest X-ray datasets | 28 MB | see the [paper](https://arxiv.org/abs/2111.00595) | Found the fluid on a public pleural-effusion X-ray; missed an obvious lobar pneumonia |
| **Teeth** | [Liodon AI YOLO11-N](https://huggingface.co/liodon-ai/dental-panoramic-detector), trained on DENTEX and OralXrays-9 | 11 MB | precision and recall about 0.6 | Marked impacted teeth and decay on 3 public panoramic X-rays |
| **Bones** | [FracAtlas ConvNeXt-Tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny), fine-tuned on [FracAtlas](https://doi.org/10.6084/m9.figshare.22363012) | 56 MB *(FP16)* | AUC 0.92 on FracAtlas's own test set | AUC **0.69** on 2,000 children's wrist X-rays (GRAZPEDWRI-DX) and **0.67** on 800 other images |
| **Body part** | MediScan's own 4-class head (chest / teeth / limb bones / other) on the chest model's features | 25 KB | — | 93 % in 5-fold cross-validation; 20 of 23 outside X-rays |

**The bone model in practice.** On 8 Wikimedia Commons X-rays it found the ankle, hip and tibia fractures and cleared a normal hand and knee. It missed a small finger fracture and a displaced wrist fracture, and called a dislocated shoulder a fracture. It is right more often than not, but it misses a real share of fractures (especially wrist and small ones), so **a negative result never rules a fracture out**. When it is less than 80 % sure either way it answers *unclear, get it checked*.

**Compression.** The original bone model is 111 MB, above GitHub's 100 MB file limit. It is stored in half precision (FP16), which halves the size with no meaningful change: on 800 outside X-rays it gave the same decision as the original on 99.9 % of images, and the largest score change was 0.004. 8-bit quantisation (28 MB) was tested and rejected because it changed 2–3 % of decisions. Details: [`backend/app/weights/README.md`](backend/app/weights/README.md).

**Two fracture models MediScan trained itself were not shipped.** Small classifiers on the chest model's features scored AUC 0.79 on FracAtlas but only 0.53–0.62 on other hospitals' X-rays. The scripts and results are kept in [`backend/training/`](backend/training/README.md) for transparency.

---

## How it works

```mermaid
flowchart LR
    A[📷 Photo / PDF / pasted text] --> B{On-device OCR}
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
    X[🩻 X-ray image] -.-> V[Server /xray]
    V --> V1[Colour-photo check] --> V2[Body-part check] --> V3[Chest / dental / bone model]
```

**Solid lines** run on the device. **Dotted lines** need the server.

### The parser, step by step

Take one line of OCR output:

```text
Platelet Count              1,50,000 /cumm      150000 - 410000
```

1. **Find the test.** It matches the longest known alias (`platelet count` → *Platelets*). Longest-first stops `Hb` matching inside `HbA1c`, and `cholesterol` inside `HDL cholesterol`. Look-alikes such as *non-HDL cholesterol* or *urine creatinine* are blocked on purpose.
2. **Read the value.** It takes the first number after the name. Lakh grouping `1,50,000` becomes `150000`, and text in brackets such as `(25-OH)` is ignored. A line can hold two tests; each reads only its own part of the line.
3. **Read the printed range.** It looks for `150000 - 410000`, `< 200` or `> 40` after the value.
4. **Convert units.** `cells/cumm` becomes ×10³/µL: the value becomes `150` and the range `150 – 410`.
5. **Sanity-check the range.** A printed range is kept only if it is well-formed and close in scale to the value; tiered ranges such as *Deficiency < 20 / Sufficiency 30 – 100* fall back to the default range.
6. **Flag it.** `150` is within `150 – 410`, so it is **Normal**.

Long sentences (the explanations printed in many lab PDFs) are skipped, and a test name on one line followed by its value on the next is joined. On phones, ML Kit returns text in column blocks, so MediScan first **rebuilds the table rows** by grouping text lines with similar vertical positions.

### The X-ray pipeline

1. **Open the image.** 16-bit PNG X-rays are scaled to 8 bits using their 0.5–99.5 percentiles, so they are not clipped to white.
2. **Refuse colour photos.** Real X-rays are greyscale or evenly tinted; a colour photo of a screen or a person is refused.
3. **Check the body part.** A small classifier on the chest model's image features decides between chest, teeth, limb bones and other, and refuses an X-ray sent to the wrong check, naming the right one.
4. **Run the model** for the chosen check and turn its scores into *likely / possible / unlikely* with a plain-language explanation.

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

**App:** Flutter 3.44 · Dart 3.12 · Material 3 · `google_mlkit_text_recognition` · `image_picker` · `pdfrx` · `fl_chart` · `shared_preferences` · `http` · tesseract.js through `dart:js_interop`

**Server:** Python 3.12 · FastAPI · SQLAlchemy 2 · Pydantic 2 · PostgreSQL 16 · Tesseract (`pytesseract`, Pillow) · Ollama (optional LLM) · Uvicorn

**X-ray models:** PyTorch (CPU) · TorchXRayVision · ONNX Runtime · NumPy

**Infrastructure:** Docker and Docker Compose · GitHub Actions (tests plus release builds for all 6 platforms)

---

## Configuration

Server environment variables (set them in `.env` when using Docker Compose):

| Variable | Default | Description |
|---|---|---|
| `DATABASE_URL` | `sqlite:///./mediscan.db` | SQLAlchemy URL. Compose sets the PostgreSQL URL for you |
| `POSTGRES_PASSWORD` | `mediscan` | Database password used by Compose. **Change it** |
| `OLLAMA_URL` | *(empty)* | Ollama base URL. If empty, summaries are rule-based |
| `OLLAMA_MODEL` | `qwen2.5:1.5b` | Any Ollama chat model |
| `LLM_TIMEOUT` | `60` | Seconds to wait for the LLM before falling back to rules |
| `CORS_ORIGINS` | `*` | Comma-separated allowed origins for the web app |
| `WITH_XRAY` | `false` | Docker build arg: install the X-ray model runtimes |
| `XRAY_MODEL` | `densenet121-res224-all` | TorchXRayVision weights to use. The default is bundled; others are downloaded |
| `XRAY_CACHE_DIR` | `~/.torchxrayvision` | Where non-bundled chest weights are downloaded (`/srv/models` in Docker) |
| `MEDISCAN_MODEL_DIR` | `~/.mediscan/models` | Where a dental or bone model is downloaded if its bundled copy is missing |
| `XRAY_TORCH_THREADS` | *(PyTorch default)* | CPU threads for the X-ray models |

To support more tests or change the explanations, edit [`app/assets/reference_ranges.json`](app/assets/reference_ranges.json). Each entry holds a test's key, name, unit, `low`/`high`, aliases and the plain-language text. Radiology terms live in [`app/assets/radiology_terms.json`](app/assets/radiology_terms.json) and medicines in [`app/assets/medicines.json`](app/assets/medicines.json).

---

## API reference

Every endpoint except `/health` needs an `X-Device-Id` header (8–64 alphanumeric characters). Data is kept separate for each device. Full OpenAPI docs are served at `/docs`.

| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/health` | Service status, and which of the LLM and the chest, dental and bone models are available |
| `PUT` | `/reports/{id}` | Create or replace a report (idempotent upsert) |
| `GET` | `/reports` | List this device's reports, newest first (`limit`, `offset`) |
| `GET` | `/reports/{id}` | Get one report |
| `DELETE` | `/reports/{id}` | Delete a report |
| `GET` | `/trends/{key}` | Time series for one test, plus a trend `direction` (`up` / `down` / `flat`) |
| `POST` | `/summarize` | Plain-language summary of a list of results (`source`: `llm` or `rules`) |
| `POST` | `/ocr` | Multipart image upload → extracted text (max 10 MB) |
| `POST` | `/xray` | Multipart X-ray image plus a `body_part` field (`chest`, `dental` or `bone`) → findings with a score and `level` (`likely` / `possible` / `unlikely`), and for dental X-rays the marked `boxes`. `422` if the image is a colour photo or a different body part (the message names the check to use instead), `503` if the X-ray runtimes are not installed |

<details>
<summary><b>Example: check a bone X-ray</b></summary>

```bash
curl -X POST http://localhost:8000/xray \
  -H "X-Device-Id: demo0device0123" \
  -F "body_part=bone" -F "file=@ankle.jpg"
```

```json
{
  "body_part": "bone",
  "model": "FracAtlas ConvNeXt-Tiny (MHkhan50, MIT)",
  "findings": [
    { "key": "fracture", "name": "Fracture (broken bone)", "probability": 0.99, "level": "likely",
      "about": "A break or crack in a bone. Signs on an X-ray include a dark line through the bone, …" }
  ],
  "boxes": [],
  "disclaimer": "An experimental open model trained on the public FracAtlas dataset … see a doctor whatever the result."
}
```
</details>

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
├── app/                                   # Flutter app (Android, iOS, web, Windows, macOS, Linux)
│   ├── assets/
│   │   ├── reference_ranges.json          # 57 tests: aliases, ranges, units, explanations
│   │   ├── radiology_terms.json           # 96 radiology terms with urgency and explanations
│   │   ├── medicines.json                 # 45 medicines for the offline guide
│   │   └── fonts/                         # Plus Jakarta Sans (OFL)
│   ├── lib/
│   │   ├── main.dart                      # app entry and theming
│   │   ├── models/models.dart             # Report, LabResult, Analyte, test groups
│   │   ├── services/
│   │   │   ├── report_parser.dart         # OCR text → structured results (pure Dart)
│   │   │   ├── explainer.dart             # offline plain-language explanations
│   │   │   ├── radiology_explainer.dart   # scan report terms, negation, urgency
│   │   │   ├── medicine_service.dart      # offline guide + openFDA labels
│   │   │   ├── document_reader.dart       # PDF text extraction and page rendering
│   │   │   ├── ocr/                       # ML Kit / Tesseract / tesseract.js, server fallback
│   │   │   ├── api_client.dart            # server client (sync, summary, OCR, X-ray)
│   │   │   ├── app_state.dart             # settings, local history, sync
│   │   │   └── reference_db.dart          # loads the reference table
│   │   ├── screens/                       # home, scan, results, history, trends,
│   │   │                                  # x-ray, scan report, medicines, settings
│   │   └── widgets/app_scope.dart         # state scope, glass cards, layout helpers
│   └── test/                              # parser, explainer, medicine and widget tests
├── backend/                               # FastAPI server
│   ├── app/
│   │   ├── main.py                        # routes
│   │   ├── xray.py                        # chest model, colour and body-part checks
│   │   ├── dental.py                      # dental panoramic model
│   │   ├── bone.py                        # bone fracture model
│   │   ├── models_store.py                # bundled-first model loading, verified downloads
│   │   ├── weights/                       # the three bundled X-ray models (95 MB) + licences
│   │   ├── data/bodypart_head.npz         # MediScan's body-part classifier (25 KB)
│   │   ├── models.py · schemas.py · db.py # database models, API schemas, session
│   │   ├── summarizer.py                  # Ollama LLM with rule-based fallback
│   │   └── ocr.py                         # Tesseract OCR
│   ├── training/                          # how the body-part and fracture models were built and tested
│   ├── tests/                             # API and X-ray tests
│   └── Dockerfile
├── docs/screenshots/
├── docker-compose.yml                     # PostgreSQL + API (+ optional Ollama)
└── .github/workflows/ci.yml               # tests and multi-platform builds
```

**Design choices**

- **Local-first.** Reports are written to the device before any network call. Sync is optional, best-effort and two-way.
- **The parser is pure Dart.** It has no I/O and no platform code, so it runs the same everywhere and is easy to unit-test.
- **OCR engines are swapped at compile time** with conditional imports (`dart.library.js_interop`), so the web build never pulls in native plugins.
- **Models are verified.** Every model file, bundled or downloaded, must match a pinned SHA-256 before it is loaded.
- **The LLM is optional and never in the critical path.** If it is missing, slow or failing, the app falls back to deterministic text.
- **Honest numbers.** Every model is tested on images from hospitals it was not trained on, and the results are published here, good or bad.

---

## Testing and CI

```bash
# App: parser, unit conversion, explainers, medicine guide and a full widget flow (26 tests)
cd app && flutter analyze && flutter test

# Server: CRUD, per-device isolation, trends, summaries, OCR and X-ray checks (23 tests)
cd backend && pytest -q
```

The parser and explainer tests include real report text from public sources, so regressions on real-world layouts are caught. The X-ray tests check, among other things, that the bundled model files match their pinned hashes.

On every push and pull request, [GitHub Actions](.github/workflows/ci.yml) runs:

| Job | What it does |
|---|---|
| `backend` | `pytest` with Tesseract installed |
| `app-test` | `flutter analyze` and `flutter test` |
| `build` | Release builds for **APK · iOS · Web · Windows · macOS · Linux**, uploaded as artifacts |
| `docker` | Builds the server image |

---

## Privacy and security

- **No account and no tracking.** The app makes no network calls unless you set a server URL, with one exception: when you ask for a medicine's official label, only the medicine's name is sent to openFDA.
- **OCR runs on the device** on every platform that has a local engine.
- **X-ray images go only to your own server**, and are analysed in memory, not stored.
- **You choose to sync.** Turning sync on is an explicit opt-in, and the server can be self-hosted on your own machine.
- **Data is kept per device:** the server only returns the reports of the device that sent them.
- **The server container runs as a non-root user**, uploads are size-limited, and model files are checked against pinned hashes.

> [!WARNING]
> The `X-Device-Id` header is an identifier, **not authentication**. Before you host the server publicly with real patient data, add proper auth (for example OAuth 2 / OIDC), HTTPS, encryption at rest and an audit log, and check your local health-data rules (HIPAA, GDPR, India's DPDP Act).

---

## Limitations

- **Lab reports.** The parser is rule-based and tuned for common English-language layouts. Handwritten, rotated or very unusual layouts may need manual corrections, which the app supports. Default ranges are general adult values, not adjusted for age, sex, pregnancy or the lab's method. OCR accuracy depends on photo quality.
- **Explanations** are short, general information, not medical advice. The scan report explainer matches known terms; it does not understand every sentence, so always read the radiologist's conclusion.
- **X-ray checks are not a diagnosis.**
  - The **chest** model only understands frontal chest X-rays, and in testing it missed an obvious lobar pneumonia.
  - The **dental** model only understands panoramic X-rays and is right about 6 times in 10.
  - The **bone** model is experimental: on other hospitals' X-rays it misses roughly a third to a half of fractures, especially wrist and small ones, and it can call a dislocation a fracture.
  - The **body-part check** can be fooled: a spine X-ray may pass as a bone X-ray.
  - Other body parts, CT and MRI images are not analysed; use the scan report explainer for their written reports. A radiologist or dentist must read every X-ray.
- **Medicine guide.** General information from public prescribing information. Doses and safety depend on the person: ask a doctor or pharmacist. The official labels are written for US healthcare professionals.

---

## Roadmap

- [x] PDF import with direct text extraction
- [x] Full blood count with differential, liver, kidney, thyroid and iron panels
- [x] Explain radiology reports (X-ray, CT, MRI, ultrasound) in plain language
- [x] Chest, dental panoramic and bone fracture X-ray checks, with a body-part check
- [x] Medicine guide linked to lab results
- [x] X-ray models bundled for offline use
- [ ] A fracture model that holds up across hospitals (trained end to end on several datasets)
- [ ] Age- and sex-specific reference ranges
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
   - New radiology term → `app/assets/radiology_terms.json` plus a case in `app/test/radiology_explainer_test.dart`
   - Server change → `backend/tests/`
3. Check that `flutter analyze`, `flutter test` and `pytest` all pass.
4. Open a pull request that describes the change.

Bug reports with a **redacted** example of the text that was parsed wrongly are especially helpful. Please never upload real patient data.

---

## License

The MediScan code is released under the [MIT License](LICENSE).

The bundled models, data and fonts keep their own licences, which the MIT licence does not override (details in [`backend/app/weights/README.md`](backend/app/weights/README.md)):

- **Chest model:** [TorchXRayVision](https://github.com/mlmed/torchxrayvision), Apache-2.0.
- **Dental model:** [Liodon AI](https://huggingface.co/liodon-ai/dental-panoramic-detector) weights, **CC BY-NC 4.0 (non-commercial use only)**, derived from Ultralytics YOLO11 (AGPL-3.0). Check that your use is allowed before deploying.
- **Bone fracture model:** [MHkhan50/fracatlas-convnext-tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny) by Muzammal Hussain, MIT; stored here in half precision. Trained on [FracAtlas](https://doi.org/10.6084/m9.figshare.22363012) (Abedeen et al., 2023, CC BY 4.0).
- **Font:** Plus Jakarta Sans, SIL Open Font License 1.1 (`app/assets/fonts/OFL.txt`).

## Acknowledgements

[Flutter](https://flutter.dev) · [Google ML Kit](https://developers.google.com/ml-kit) · [Tesseract OCR](https://github.com/tesseract-ocr/tesseract) · [tesseract.js](https://github.com/naptha/tesseract.js) · [fl_chart](https://github.com/imaNNeo/fl_chart) · [pdfrx](https://github.com/espresso3389/pdfrx) · [FastAPI](https://fastapi.tiangolo.com) · [TorchXRayVision](https://github.com/mlmed/torchxrayvision) · [Liodon AI](https://huggingface.co/liodon-ai) · [MHkhan50/fracatlas-convnext-tiny](https://huggingface.co/MHkhan50/fracatlas-convnext-tiny) · [FracAtlas](https://doi.org/10.6084/m9.figshare.22363012) · [GRAZPEDWRI-DX](https://doi.org/10.6084/m9.figshare.14825193) · [ONNX Runtime](https://onnxruntime.ai) · [Plus Jakarta Sans](https://github.com/tokotype/PlusJakartaSans) · [openFDA](https://open.fda.gov) · [Ollama](https://ollama.com) · [Qwen2.5](https://github.com/QwenLM/Qwen2.5)

<div align="center"><sub>Built with Flutter and FastAPI. If this helped you, consider giving it a ⭐</sub></div>
