import io, json, sys, time, urllib.request
import numpy as np
from PIL import Image
sys.path.insert(0, sys.argv[1])
from app import bone, xray
torch_ok = xray._load()
H = {"User-Agent": "mediscan-eval/1.0"}
def get(u):
    for a in range(5):
        try: return urllib.request.urlopen(urllib.request.Request(u, headers=H), timeout=60).read()
        except Exception as e: time.sleep(4 * (a + 1))
rows, scores, labels, srcs = [], [], [], []
for split in ("test", "train"):
    for off in range(0, 600, 100):
        d = json.loads(get(f"https://datasets-server.huggingface.co/rows?dataset=tirandazdylan/open-radiograph-findings&config=default&split={split}&offset={off}&length=100"))
        for r in d["rows"]:
            r = r["row"]
            if "fracatlas" in r["source"].lower(): continue
            rows.append((r["image"]["src"], r["objects"]["label"], r["source"]))
        if len(rows) >= 240: break
    if len(rows) >= 240: break
print("rows", len(rows), set(s for *_, s in rows), flush=True)
for src, labs, s in rows[:240]:
    b = get(src)
    if not b: continue
    img = xray.open_image(b) if hasattr(xray, "open_image") else Image.open(io.BytesIO(b))
    scores.append(bone._predict(img)); labels.append(int(any("fract" in l.lower() for l in labs)))
y, s = np.array(labels), np.array(scores)
o = np.argsort(s); r = np.empty(len(s)); r[o] = np.arange(1, len(s)+1); p = y == 1
auc = (r[p].sum() - p.sum()*(p.sum()+1)/2) / (p.sum()*(~p).sum())
print(f"n={len(y)} fractures={p.sum()} auc={auc:.3f} sens@0.5={(s[p]>=.5).mean():.2f} spec@0.5={(s[~p]<.5).mean():.2f} median_normal={np.median(s[~p]):.2f}")
