"""Features exactly as the server computes them: xray.open_image -> exif_transpose -> bone._features."""
import csv, sys, time
import numpy as np, torch
from PIL import ImageOps, ImageFile
ImageFile.LOAD_TRUNCATED_IMAGES = True
sys.path.insert(0, sys.argv[1])
from app import bone, xray
listing, out = sys.argv[2], sys.argv[3]
xray._load(); torch.set_num_threads(4)
rows = list(csv.DictReader(open(listing)))
X, y, src = [], [], []
t0 = time.time(); log = open(out + ".log", "w")
for k, r in enumerate(rows):
    try:
        img = ImageOps.exif_transpose(xray.open_image(open(r["path"], "rb").read()))
        X.append(bone._features(img)); y.append(int(r["fractured"])); src.append(r.get("source", ""))
    except Exception as e:
        print("skip", r["path"], e, file=log, flush=True)
    if k % 100 == 0: print(k, len(rows), f"{time.time()-t0:.0f}s", file=log, flush=True)
np.savez(out, X=np.array(X, dtype=np.float32), y=np.array(y), src=np.array(src))
print("done", time.time() - t0, file=log, flush=True)
