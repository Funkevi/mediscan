"""Multi-source fracture head on frozen features, chosen by leave-one-source-out AUC.

usage: fit2.py out.npz test.npz src1.npz [src2.npz ...]
Each source counts equally in training; the threshold targets ~80 % sensitivity
on out-of-fold predictions. test.npz is never used for any choice.
"""
import json, sys
import numpy as np, torch

out, test_file, files = sys.argv[1], sys.argv[2], sys.argv[3:]
srcs = [np.load(f) for f in files]
names = [f.split("/")[-1] for f in files]
Xs = [s["X"].astype(np.float32) for s in srcs]
ys = [s["y"].astype(np.float32) for s in srcs]


def auc(s, t):
    o = np.argsort(s); r = np.empty(len(s)); r[o] = np.arange(1, len(s) + 1)
    p = t == 1
    return (r[p].sum() - p.sum() * (p.sum() + 1) / 2) / (p.sum() * (~p).sum())


def fit(Xl, yl, wd):
    X = np.concatenate(Xl); y = np.concatenate(yl)
    # each source and each class within it gets equal total weight
    w = np.concatenate([np.where(yy == 1, 0.5 / yy.sum(), 0.5 / (1 - yy).sum()) / len(Xl) for yy in yl]) * len(y)
    mu, sd = X.mean(0), X.std(0) + 1e-6
    Z = torch.from_numpy((X - mu) / sd); Y = torch.from_numpy(y); W = torch.from_numpy(w.astype(np.float32))
    torch.manual_seed(0)
    lin = torch.nn.Linear(Z.shape[1], 1)
    opt = torch.optim.LBFGS(lin.parameters(), max_iter=300, line_search_fn="strong_wolfe")

    def closure():
        opt.zero_grad()
        loss = (torch.nn.functional.binary_cross_entropy_with_logits(lin(Z).squeeze(1), Y, reduction="none") * W).mean()
        loss = loss + wd * (lin.weight ** 2).sum()
        loss.backward(); return loss
    opt.step(closure)
    return mu, sd, lin.weight.detach().numpy().astype(np.float32), lin.bias.detach().numpy().astype(np.float32)


def score(m, X):
    mu, sd, w, b = m
    return 1 / (1 + np.exp(-(((X - mu) / sd) @ w.T + b)[:, 0]))


best = None
for wd in (1e-4, 1e-3, 1e-2, 3e-2, 1e-1, 3e-1):
    lo = []
    for i in range(len(Xs)):
        m = fit([x for j, x in enumerate(Xs) if j != i], [y for j, y in enumerate(ys) if j != i], wd)
        lo.append(auc(score(m, Xs[i]), ys[i]))
    print(f"wd={wd}: leave-one-source-out AUC " + ", ".join(f"{n}={a:.3f}" for n, a in zip(names, lo)), flush=True)
    if best is None or np.mean(lo) > best[0]:
        best = (np.mean(lo), wd, lo)
_, wd, lo = best

# out-of-fold scores on all training data for the threshold
rng = np.random.default_rng(0)
folds = [rng.integers(0, 5, len(y)) for y in ys]
oof = [np.zeros(len(y)) for y in ys]
for k in range(5):
    m = fit([x[f != k] for x, f in zip(Xs, folds)], [y[f != k] for y, f in zip(ys, folds)], wd)
    for i in range(len(Xs)):
        oof[i][folds[i] == k] = score(m, Xs[i][folds[i] == k])
pos = np.sort(np.concatenate([o[y == 1] for o, y in zip(oof, ys)]))
thr = float(pos[int(len(pos) * 0.2)])

m = fit(Xs, ys, wd)
t = np.load(test_file); st = score(m, t["X"].astype(np.float32)); yt = t["y"]
res = {
    "sources": names, "weight_decay": wd,
    "leave_one_source_out_auc": {n: round(float(a), 3) for n, a in zip(names, lo)},
    "outside_test": test_file.split("/")[-1], "outside_n": int(len(yt)),
    "outside_auc": round(float(auc(st, yt)), 3),
    "outside_sensitivity": round(float((st[yt == 1] >= thr).mean()), 2),
    "outside_specificity": round(float((st[yt == 0] < thr).mean()), 2),
    "threshold": round(thr, 3), "hidden": 0,
}
print(json.dumps(res, indent=1))
mu, sd, w, b = m
np.savez_compressed(out, mu=mu, sd=sd, threshold=np.float32(thr), hidden=np.int32(0), **{"1_weight": w, "1_bias": b})
json.dump(res, open(out + ".json", "w"), indent=1)
