"""Train a 4-way body-part head (chest/dental/bone/other) on frozen DenseNet features."""
import sys, json, numpy as np
from collections import Counter
feat, out = sys.argv[1], sys.argv[2]
import glob
ds = [np.load(f, allow_pickle=True) for f in sorted(glob.glob(feat))]
X, y, src, path = (np.concatenate([d[k] for d in ds]) for k in ("X", "y", "src", "path"))
C = ["chest", "dental", "bone", "other"]
tr = np.array([not v.startswith("test:") for v in y])
Xt, yt, st = X[tr], np.array([C.index(v) for v in y[tr]]), src[tr]
def fit(X, y, l2=1e-2, it=600, lr=0.5):
    mu, sd = X.mean(0), X.std(0) + 1e-6; Z = (X - mu) / sd
    w = np.bincount(y, minlength=4); cw = (len(y) / (4 * np.maximum(w, 1)))[y]  # class balance
    W = np.zeros((Z.shape[1], 4)); b = np.zeros(4); Y = np.eye(4)[y]
    for _ in range(it):
        P = softmax(Z @ W + b); G = (P - Y) * cw[:, None] / len(y)
        W -= lr * (Z.T @ G + l2 * W); b -= lr * G.sum(0)
    return dict(mu=mu, sd=sd, W=W, b=b)
def softmax(a): a = a - a.max(1, keepdims=True); e = np.exp(a); return e / e.sum(1, keepdims=True)
def pred(m, X): return softmax(((X - m["mu"]) / m["sd"]) @ m["W"] + m["b"])
rng = np.random.default_rng(0)
print("train counts:", {C[k]: v for k, v in Counter(yt).items()}, "sources:", dict(Counter(st)))
# 1) random 5-fold
idx = rng.permutation(len(yt)); folds = np.array_split(idx, 5); conf = np.zeros((4, 4), int)
for f in folds:
    m = fit(Xt[np.setdiff1d(idx, f)], yt[np.setdiff1d(idx, f)]); p = pred(m, Xt[f]).argmax(1)
    for a, b_ in zip(yt[f], p): conf[a, b_] += 1
print("5-fold accuracy %.3f" % (np.trace(conf) / conf.sum())); print("confusion (rows=true):", C); print(conf)
# 2) leave-one-source-out: does it generalise to a dataset it never saw?
print("leave-one-source-out:")
for s in sorted(set(st)):
    te = st == s
    if len(set(yt[~te])) < 4: print(f"  {s:22} skipped (only source of its class)"); continue
    m = fit(Xt[~te], yt[~te]); p = pred(m, Xt[te]).argmax(1)
    print(f"  {s:22} n={te.sum():4} true={C[yt[te][0]]:6} acc={np.mean(p == yt[te]):.3f}  predicted={dict(Counter(C[k] for k in p))}")
m = fit(Xt, yt)
# 3) external test: Wikimedia Commons images, never trained on
te = ~tr; P = pred(m, X[te])
print("external (Wikimedia Commons) test:")
for pth, lab, pr in zip(path[te], y[te], P):
    print(f"  {pth.replace(chr(92), '/').split('/')[-1]:24} {lab[5:]:7} -> " + " ".join(f"{c}={v:.2f}" for c, v in zip(C, pr)))
np.savez(out, mu=m["mu"].astype(np.float32), sd=m["sd"].astype(np.float32), W=m["W"].astype(np.float32), b=m["b"].astype(np.float32), classes=np.array(C))
json.dump({"classes": C, "n_train": int(len(yt)), "cv_accuracy": float(np.trace(conf) / conf.sum()), "confusion": conf.tolist()}, open(out + ".json", "w"), indent=1)
print("saved", out)
