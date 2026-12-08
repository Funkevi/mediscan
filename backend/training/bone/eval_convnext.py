import csv, json, sys, os, time
import numpy as np, onnxruntime as ort
from PIL import Image, ImageOps, ImageFile
ImageFile.LOAD_TRUNCATED_IMAGES = True
sys.path.insert(0, sys.argv[1]); from app.xray import open_image
mdir = sys.argv[2]; cfg = json.load(open(f"{mdir}/config.json"))["classifier"]
so = ort.SessionOptions(); so.intra_op_num_threads = 4
sess = ort.InferenceSession(f"{mdir}/{cfg['file']}", so, providers=["CPUExecutionProvider"])
def prob(img):
    img = ImageOps.exif_transpose(img).convert("L"); S = cfg["size"]; s = S / max(img.size)
    w, h = max(1, round(img.width * s)), max(1, round(img.height * s))
    c = Image.new("L", (S, S)); c.paste(img.resize((w, h), Image.BILINEAR), ((S - w) // 2, (S - h) // 2))
    g = np.asarray(c, np.float32) / 255
    x = np.stack([(g - m) / sd for m, sd in zip(cfg["mean"], cfg["std"])])[None].astype(np.float32)
    return float(1 / (1 + np.exp(-sess.run(None, {"image": x})[0][0, 0] / cfg["temperature"])))
def auc(s, t):
    o = np.argsort(s); r = np.empty(len(s)); r[o] = np.arange(1, len(s) + 1); p = t == 1
    return (r[p].sum() - p.sum() * (p.sum() + 1) / 2) / (p.sum() * (~p).sum())
for listing in sys.argv[3:]:
    base = os.path.dirname(listing); rows = list(csv.DictReader(open(listing)))
    s, y = [], []; t0 = time.time()
    for r in rows:
        s.append(prob(open_image(open(os.path.join(base, r["path"]), "rb").read()))); y.append(int(r["fractured"]))
    s, y = np.array(s), np.array(y); th = cfg["threshold"]; conf = np.maximum(s, 1 - s) >= cfg["refer_below_confidence"]
    print(f"{listing}: n={len(y)} fx={y.sum()} AUC={auc(s,y):.3f} sens={(s[y==1]>=th).mean():.2f} spec={(s[y==0]<th).mean():.2f} "
          f"| confident {conf.mean():.0%}: sens={(s[(y==1)&conf]>=th).mean():.2f} spec={(s[(y==0)&conf]<th).mean():.2f} | {(time.time()-t0)/len(y):.2f}s/img", flush=True)
    np.save(listing + ".convnext.npy", s)
