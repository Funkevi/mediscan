"""Train a small fracture classifier on frozen features; report honest test metrics."""
import json, sys
import numpy as np, torch

d = np.load(sys.argv[1]); out = sys.argv[2]
X, y, meta = d["X"].astype(np.float32), d["y"].astype(np.float32), d["meta"]
rng = np.random.default_rng(0)
idx = {c: rng.permutation(np.where(y == c)[0]) for c in (0, 1)}
split = {"train": [], "val": [], "test": []}
for c, ids in idx.items():
    n = len(ids); a, b = int(n * .7), int(n * .85)
    split["train"] += list(ids[:a]); split["val"] += list(ids[a:b]); split["test"] += list(ids[b:])
tr, va, te = (np.array(split[k]) for k in ("train", "val", "test"))
mu, sd = X[tr].mean(0), X[tr].std(0) + 1e-6
Z = (X - mu) / sd

def auc(s, t):
    o = np.argsort(s); r = np.empty(len(s)); r[o] = np.arange(1, len(s) + 1)
    p = t == 1; return (r[p].sum() - p.sum() * (p.sum() + 1) / 2) / (p.sum() * (~p).sum())

def train(hidden, wd, epochs=300):
    torch.manual_seed(0)
    dim = Z.shape[1]
    net = torch.nn.Sequential(torch.nn.Dropout(0.3), torch.nn.Linear(dim, 1)) if hidden == 0 else \
        torch.nn.Sequential(torch.nn.Dropout(0.3), torch.nn.Linear(dim, hidden), torch.nn.ReLU(), torch.nn.Dropout(0.3), torch.nn.Linear(hidden, 1))
    opt = torch.optim.AdamW(net.parameters(), lr=1e-3, weight_decay=wd)
    pos_w = torch.tensor((y[tr] == 0).sum() / (y[tr] == 1).sum())
    xt, yt = torch.from_numpy(Z[tr]), torch.from_numpy(y[tr])
    best, best_state = -1, None
    for ep in range(epochs):
        net.train(); perm = torch.randperm(len(xt))
        for i in range(0, len(xt), 128):
            j = perm[i:i + 128]
            loss = torch.nn.functional.binary_cross_entropy_with_logits(net(xt[j]).squeeze(1), yt[j], pos_weight=pos_w)
            opt.zero_grad(); loss.backward(); opt.step()
        if ep % 10 == 9:
            net.eval()
            with torch.no_grad(): s = net(torch.from_numpy(Z[va])).squeeze(1).numpy()
            a = auc(s, y[va])
            if a > best: best, best_state = a, {k: v.clone() for k, v in net.state_dict().items()}
    net.load_state_dict(best_state); net.eval()
    return net, best

results = []
for hidden in (0, 256):
    for wd in (1e-3, 1e-2, 1e-1):
        net, a = train(hidden, wd); results.append((a, hidden, wd, net))
        print(f"hidden={hidden} wd={wd} val_auc={a:.3f}", flush=True)
a, hidden, wd, net = max(results, key=lambda r: r[0])

with torch.no_grad():
    sv = torch.sigmoid(net(torch.from_numpy(Z[va])).squeeze(1)).numpy()
    st = torch.sigmoid(net(torch.from_numpy(Z[te])).squeeze(1)).numpy()
# Threshold giving ~80% sensitivity on validation (missing fractures is the costly error).
pos = np.sort(sv[y[va] == 1]); thr = float(pos[int(len(pos) * 0.2)])
def rates(s, t, th):
    p = s >= th; return float((p & (t == 1)).sum() / (t == 1).sum()), float((~p & (t == 0)).sum() / (t == 0).sum())
sens, spec = rates(st, y[te], thr)
test_auc = float(auc(st, y[te]))
print(f"chosen hidden={hidden} wd={wd}; TEST auc={test_auc:.3f} sens={sens:.2f} spec={spec:.2f} thr={thr:.3f}")
for k, name in enumerate(["hand", "leg", "hip", "shoulder"]):
    m = meta[te][:, k] == 1
    if m.sum() > 5 and len(set(y[te][m])) == 2:
        print(f"  {name}: n={m.sum()} auc={auc(st[m], y[te][m]):.3f}")
state = {k: v.numpy() for k, v in net.state_dict().items()}
np.savez_compressed(out, mu=mu, sd=sd, threshold=np.float32(thr), hidden=np.int32(hidden),
                    **{k.replace(".", "_"): v for k, v in state.items()})
json.dump({"test_auc": round(test_auc, 3), "test_sensitivity": round(sens, 2), "test_specificity": round(spec, 2),
           "n_test": int(len(te)), "threshold": round(thr, 3), "hidden": int(hidden)}, open(out + ".json", "w"), indent=1)
