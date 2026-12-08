import sys, glob, os, numpy as np
from PIL import Image
def metrics(p):
    img = Image.open(p).convert("RGB").resize((128, 128))
    a = np.asarray(img, dtype=np.float32)
    sat = np.asarray(img.convert("HSV"))[..., 1].mean()
    c = (a - a.mean(axis=2, keepdims=True)).reshape(-1, 3)  # chroma per pixel
    u, s, vt = np.linalg.svd(c - 0, full_matrices=False)
    resid = c - (c @ vt[0])[:, None] * vt[0][None]
    r = np.linalg.norm(resid, axis=1)
    return sat, np.linalg.norm(c, axis=1).mean(), r.mean(), np.percentile(r, 95)
for p in sorted(glob.glob(sys.argv[1] + "/*")):
    if p.endswith(".pdf"): continue
    print(f"{os.path.basename(p):24} sat={metrics(p)[0]:6.1f} chroma={metrics(p)[1]:6.1f} resid_mean={metrics(p)[2]:5.1f} resid95={metrics(p)[3]:5.1f}")
