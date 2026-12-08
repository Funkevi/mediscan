"""ROCOv2 caption-filtered X-ray samples; exclusions applied locally (the API has no NOT)."""
import json, os, random, sys, time, urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
OUT = sys.argv[1]; API = "https://datasets-server.huggingface.co"; H = {"User-Agent": "dataset-sampler/1.0"}
def anyof(ws): return "(" + " OR ".join(f"\"caption\" ILIKE '%{w}%'" for w in ws) + ")"
XR = anyof(["radiograph", "x-ray", "x ray", "xray", "plain film"])
JOBS = [
 ("chest", "train", anyof(["chest radiograph", "chest x-ray", "chest x ray", "chest film", "chest xray"]), ["lateral", "ct ", "computed", "mri", "tomograph"], 400),
 ("bone", "train", XR + " AND " + anyof(["knee", "ankle", "wrist", "hand", "elbow", "shoulder", "femur", "tibia", "humerus", "forearm", "foot", "fibula", "finger", "hip"]),
  ["chest", "lung", "skull", "spine", "abdom", "dental", "teeth", "tooth", "panoramic", "ct ", "computed", "mri", "magnetic", "ultraso", "tomograph"], 450),
 ("other", "train", anyof(["abdominal radiograph", "abdominal x-ray", "abdomen x-ray", "plain abdominal", "kub", "skull radiograph", "skull x-ray", "spine radiograph", "spine x-ray", "spinal radiograph", "lumbar radiograph", "cervical radiograph", "pelvic radiograph", "radiograph of the spine", "radiograph of the abdomen", "radiograph of the skull"]),
  ["chest", "ct ", "computed", "mri", "magnetic", "tomograph", "ultraso"], 450),
]
def get(url, tries=6):
    for a in range(tries):
        try: return urllib.request.urlopen(urllib.request.Request(url, headers=H), timeout=60).read()
        except Exception as e: print("  retry", str(e)[:60], flush=True); time.sleep(5 * (a + 1))
def page(split, where, off, n=100):
    b = get(f"{API}/filter?" + urllib.parse.urlencode({"dataset": "eltorio/ROCOv2-radiology", "config": "default", "split": split, "offset": off, "length": n, "where": where}))
    return json.loads(b) if b else {}
for label, split, where, excl, n in JOBS:
    d = os.path.join(OUT, label); os.makedirs(d, exist_ok=True)
    total = page(split, where, 0, 1).get("num_rows_total", 0); print(label, "total", total, flush=True)
    keep = []
    offs = list(range(0, total, 100)); random.Random(1).shuffle(offs)
    for off in offs:
        if len(keep) >= n * 1.2: break
        for r in page(split, where, off).get("rows", []):
            cap = r["row"]["caption"].lower()
            if any(x in cap for x in excl): continue
            keep.append(r["row"]["image"]["src"])
        time.sleep(1)
    random.Random(2).shuffle(keep); keep = keep[:n]
    def dl(i_s):
        i, s = i_s; fn = os.path.join(d, f"roco3_{label}_{i:04d}.img")
        if os.path.exists(fn): return 1
        b = get(s)
        if b: open(fn, "wb").write(b); return 1
        return 0
    with ThreadPoolExecutor(4) as ex: print("  saved", sum(ex.map(dl, enumerate(keep))), "of", len(keep), flush=True)
print("DONE")
