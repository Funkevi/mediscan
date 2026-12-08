"""Extract frozen TorchXRayVision DenseNet features for FracAtlas images."""
import csv, sys, time
import numpy as np, torch, torch.nn.functional as F
import torchxrayvision as xrv
from PIL import Image, ImageOps, ImageFile
ImageFile.LOAD_TRUNCATED_IMAGES = True

root, out, res = sys.argv[1], sys.argv[2], int(sys.argv[3])
torch.set_num_threads(4); torch.set_flush_denormal(True)
model = xrv.models.DenseNet(weights="densenet121-res224-all").eval()

def prep(path):
    img = ImageOps.exif_transpose(Image.open(path)).convert("L")
    w, h = img.size; s = max(w, h)
    canvas = Image.new("L", (s, s), 0); canvas.paste(img, ((s - w) // 2, (s - h) // 2))
    a = np.asarray(canvas.resize((res, res), Image.BILINEAR), dtype=np.float32)
    return torch.from_numpy(xrv.datasets.normalize(a, 255))[None]

rows = list(csv.DictReader(open(f"{root}/dataset.csv")))
feats, labels, meta = [], [], []
LOG = open(out + ".log", "w"); t0 = time.time()
with torch.no_grad():
    for i in range(0, len(rows), 16):
        batch = rows[i:i + 16]
        x = torch.stack([prep(f"{root}/images/{'Fractured' if r['fractured']=='1' else 'Non_fractured'}/{r['image_id']}") for r in batch])
        fs = []
        for xx in (x, torch.flip(x, dims=[3])):
            f = F.relu(model.features(xx))
            fs.append(torch.cat([F.adaptive_avg_pool2d(f, 1).flatten(1), F.adaptive_max_pool2d(f, 1).flatten(1)], 1))
        feats.append(((fs[0] + fs[1]) / 2).numpy())
        labels += [int(r["fractured"]) for r in batch]
        meta += [[int(r[k]) for k in ("hand", "leg", "hip", "shoulder", "hardware")] for r in batch]
        if True:
            print(i, len(rows), f"{time.time()-t0:.0f}s", file=LOG, flush=True)
np.savez(out, X=np.concatenate(feats), y=np.array(labels), meta=np.array(meta))
print("done", time.time() - t0, file=LOG, flush=True)
