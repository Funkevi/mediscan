"""Fetch labelled X-ray images from public HF datasets via the datasets-server API."""
import json, os, random, sys, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
OUT = sys.argv[1]
API = "https://datasets-server.huggingface.co"
H = {"User-Agent": "dataset-sampler/1.0"}
XR = "\"cui\" LIKE '%C1306645%'"
def anyof(words): return "(" + " OR ".join(f"\"caption\" ILIKE '%{w}%'" for w in words) + ")"
EXCL = {}
def none(words):
    EXCL["next"] = [w.lower() for w in words]; return "__NONE__"
NONLIMB = ["chest", "lung", "skull", "spine", "abdom", "dental", "teeth", "tooth", "panoramic", "CT ", "computed", "MRI", "magnetic"]
XR = anyof(["radiograph", "x-ray", "x ray", "xray", "plain film"])
JOBS = [
 ("chest", "eltorio/ROCOv2-radiology", "train", anyof(["chest radiograph", "chest x-ray", "chest x ray", "chest film", "chest xray"]) + " AND " + none(["lateral", "CT ", "computed", "MRI"]), 400),
 ("bone", "eltorio/ROCOv2-radiology", "train", XR + " AND " + anyof(["knee", "ankle", "wrist", "hand ", "elbow", "shoulder", "femur", "tibia", "humerus", "forearm", "foot", "radius", "fibula", "finger", "hip "]) + " AND " + none(NONLIMB), 450),
 ("other", "eltorio/ROCOv2-radiology", "train", anyof(["abdominal radiograph", "abdominal x-ray", "abdomen x-ray", "plain abdominal", "KUB", "skull radiograph", "skull x-ray", "spine radiograph", "spine x-ray", "lumbar radiograph", "cervical radiograph", "sinus", "pelvic radiograph", "lateral radiograph of the spine"]) + " AND " + none(["chest", "CT ", "computed", "MRI"]), 450),
 ("other", "eltorio/ROCOv2-radiology", "validation", anyof(["CT scan", "computed tomography", "MRI", "magnetic resonance", "ultrasound", "sonograph", "angiogra"]), 350),
]
def get(url, tries=6):
    for a in range(tries):
        try: return urllib.request.urlopen(urllib.request.Request(url, headers=H), timeout=60).read()
        except Exception as e:
            print("  retry", str(e)[:80], flush=True); time.sleep(5 * (a + 1))
    return None
def rows(ds, split, where, offset, length):
    q = {"dataset": ds, "config": "default", "split": split, "offset": offset, "length": length}
    if where: q["where"] = where
    b = get(f"{API}/{'filter' if where else 'rows'}?" + urllib.parse.urlencode(q))
    return json.loads(b) if b else {}
def img_src(row):
    for v in row.values():
        if isinstance(v, dict) and "src" in v: return v["src"]
JOBS2 = []
for label, ds, split, where, n in JOBS:
    pass
for label, ds, split, where, n in JOBS:
    d = os.path.join(OUT, label); os.makedirs(d, exist_ok=True)
    first = rows(ds, split, where, 0, 1); total = first.get("num_rows_total", 0)
    if first.get("error"): print("  ERROR", first["error"], flush=True)
    print(f"{label:6} {ds} total={total}", flush=True)
    if not total: continue
    rng = random.Random(0); starts = list(range(0, total, 100)); rng.shuffle(starts)
    srcs = []
    for s in starts:
        if len(srcs) >= n: break
        page = rows(ds, split, where, s, 100).get("rows", [])
        rng.shuffle(page)
        srcs += [img_src(r["row"]) for r in page[: max(10, n // max(1, total // 100 + 1) * 2)]]
        time.sleep(1)
    srcs = [s for s in srcs if s][:n]
    tag = ds.split("/")[1][:12] + "_" + split[:3]
    def dl(i_s):
        i, s = i_s; fn = os.path.join(d, f"{tag}_{i:04d}.img")
        if os.path.exists(fn): return 1
        b = get(s)
        if b: open(fn, "wb").write(b); return 1
        return 0
    with ThreadPoolExecutor(6) as ex: got = sum(ex.map(dl, enumerate(srcs)))
    print(f"   saved {got}", flush=True)
# Panoramic dental X-rays: images are plain files in the repo.
d = os.path.join(OUT, "dental"); os.makedirs(d, exist_ok=True)
tree = json.loads(get("https://huggingface.co/api/datasets/ismaelportog/Panoramic_Radiographs_for_Dental_Condition/tree/main/train/images"))
files = [f["path"] for f in tree if f["path"].lower().endswith((".jpg", ".png", ".jpeg"))]
random.Random(0).shuffle(files)
def dl2(i_p):
    i, p = i_p; fn = os.path.join(d, f"pano_{i:04d}.img")
    if os.path.exists(fn): return 1
    b = get("https://huggingface.co/datasets/ismaelportog/Panoramic_Radiographs_for_Dental_Condition/resolve/main/" + urllib.parse.quote(p))
    if b: open(fn, "wb").write(b); return 1
    return 0
with ThreadPoolExecutor(4) as ex: print("dental files saved", sum(ex.map(dl2, enumerate(files[:250]))), "of", len(files), flush=True)
print("DONE")
