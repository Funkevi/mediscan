import sys, numpy as np
h = np.load(sys.argv[1]); d = np.load(sys.argv[2])
z = (d["X"] - h["mu"]) / h["sd"]
layers = [(h["1_weight"], h["1_bias"])] + ([(h["4_weight"], h["4_bias"])] if int(h["hidden"]) else [])
for i, (w, b) in enumerate(layers):
    z = z @ w.T + b
    if i < len(layers) - 1: z = np.maximum(z, 0)
p = 1 / (1 + np.exp(-z[:, 0])); y = d["y"]; thr = float(h["threshold"])
o = np.argsort(p); r = np.empty(len(p)); r[o] = np.arange(1, len(p) + 1); pos = y == 1
auc = (r[pos].sum() - pos.sum() * (pos.sum() + 1) / 2) / (pos.sum() * (~pos).sum())
print(f"n={len(y)} fx={pos.sum()} AUC={auc:.3f} sens={(p[pos]>=thr).mean():.2f} spec={(p[~pos]<thr).mean():.2f}")
