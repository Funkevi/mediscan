"""Fetch labelled X-ray images from public HF datasets via the datasets-server API."""
import json, os, random, sys, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
OUT = sys.argv[1]
API = "https://datasets-server.huggingface.co"
H = {"User-Agent": "dataset-sampler/1.0"}
XR = "\"cui\" LIKE '%C1306645%'"
def anyof(words): return "(" + " OR ".join(f"\"caption\" ILIKE '%{w}%'" for w in words) + ")"
def none(words): return " AND ".join(f"\"caption\" NOT ILIKE '%{w}%'" for w in words)
NONLIMB = ["chest", "lung", "skull", "spine", "abdom", "dental", "teeth", "tooth", "panoramic", "CT ", "computed", "MRI", "magnetic"]
JOBS = [
 # (label, dataset, split, where, n)
 ("chest", "g-ronimo/NIH-Chest-X-ray-dataset_resized300px", "train", None, 600),
 ("chest", "hf-vision/chest-xray-pneumonia", "test", None, 300),
 ("chest", "eltorio/ROCOv2-radiology", "train", XR + " AND " + anyof(["chest radiograph", "chest x-ray", "chest x ray", "chest film"]) + " AND " + none(["lateral", "CT ", "computed"]), 400),
 ("dental", "ismaelportog/Panoramic_Radiographs_for_Dental_Condition", "train", None, 250),
 ("dental", "eltorio/ROCOv2-radiology", "train", anyof(["panoramic radiograph", "orthopantomogra", "panoramic x-ray", "OPG"]), 200),
 ("bone", "tirandazdylan/open-radiograph-findings", "train", None, 300),
 ("bone", "Mahadih534/x-ray_bone-fracture-Dataset", "train", None, 250),
 ("bone", "LibreYOLO/x-ray-rheumatology", "train", None, 150),
 ("bone", "eltorio/ROCOv2-radiology", "train", XR + " AND " + anyof(["knee", "ankle", "wrist", "hand ", "elbow", "shoulder", "femur", "tibia", "humerus", "forearm", "foot", "radius", "fibula", "finger", "hip "]) + " AND " + none(NONLIMB), 450),
 ("other", "eltorio/ROCOv2-radiology", "train", XR + " AND " + anyof(["abdominal radiograph", "abdominal x-ray", "abdomen x-ray", "plain abdominal", "KUB", "skull", "lumbar spine", "cervical spine", "lateral spine", "sinus", "pelvic radiograph"]) + " AND " + none(["chest", "CT ", "computed", "MRI"]), 450),
 ("other", "eltorio/ROCOv2-radiology", "train", "(\"cui\" LIKE '%C0040405%' OR \"cui\" LIKE '%C0024485%' OR \"cui\" LIKE '%C0041618%')", 350),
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
for label, ds, split, where, n in JOBS:
    d = os.path.join(OUT, label); os.makedirs(d, exist_ok=True)
    first = rows(ds, split, where, 0, 1); total = first.get("num_rows_total", 0)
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
    tag = ds.split("/")[1][:12]
    def dl(i_s):
        i, s = i_s; fn = os.path.join(d, f"{tag}_{i:04d}.img")
        if os.path.exists(fn): return 1
        b = get(s)
        if b: open(fn, "wb").write(b); return 1
        return 0
    with ThreadPoolExecutor(6) as ex: got = sum(ex.map(dl, enumerate(srcs)))
    print(f"   saved {got}", flush=True)
print("DONE")
