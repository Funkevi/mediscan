"""Extract pooled DenseNet features exactly as backend/app/xray.py preprocesses."""
import glob, os, random, sys, time
import numpy as np, torch, torchxrayvision as xrv
from PIL import Image, ImageOps
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))  # backend/
from app.xray import to_8bit
torch.set_num_threads(2); torch.set_flush_denormal(True)
data, frac, samples, out, log = sys.argv[1:6]
shard, nshard = int(sys.argv[6]), int(sys.argv[7])
model = xrv.models.DenseNet(weights="densenet121-res224-all").eval()
def prep(p):
    img = to_8bit(ImageOps.exif_transpose(Image.open(p))); img.load()
    a = xrv.datasets.normalize(np.asarray(img.convert("L"), dtype=np.float32), 255)[None]
    a = xrv.datasets.XRayCenterCrop()(a); a = xrv.datasets.XRayResizer(224)(a)
    return torch.from_numpy(a)
items = []  # (path, label, source)
for lab in ("chest", "dental", "bone", "other"):
    for p in sorted(glob.glob(os.path.join(data, lab, "*"))):
        items.append((p, lab, os.path.basename(p).rsplit("_", 1)[0]))
fr = sorted(glob.glob(os.path.join(frac, "images", "*", "*.jpg"))); random.Random(0).shuffle(fr)
items += [(p, "bone", "fracatlas") for p in fr[:600]]
items += [(p, "test:" + os.path.basename(p).split("_")[0], "commons") for p in sorted(glob.glob(os.path.join(samples, "*"))) if not p.endswith(".pdf")]
items = items[shard::nshard]
L = open(log, "w"); X, Y, S, P = [], [], [], []; t0 = time.time()
with torch.no_grad():
    for i in range(0, len(items), 32):
        xs, keep = [], []
        for it in items[i:i + 32]:
            try: xs.append(prep(it[0])); keep.append(it)
            except Exception as e: print("skip", it[0], e, file=L, flush=True)
        if not xs: continue
        X.append(model.features2(torch.stack(xs)).numpy())
        for p, lab, src in keep: Y.append(lab); S.append(src); P.append(p)
        print(i, len(items), f"{time.time()-t0:.0f}s", file=L, flush=True)
np.savez(out, X=np.concatenate(X), y=np.array(Y), src=np.array(S), path=np.array(P))
print("done", len(Y), f"{time.time()-t0:.0f}s", file=L, flush=True)
