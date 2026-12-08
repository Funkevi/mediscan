import sys, glob, numpy as np
exec(open(sys.argv[1]).read().split("rng = np.random.default_rng(0)")[0].replace("feat, out = sys.argv[1], sys.argv[2]", "feat, out = sys.argv[2], None"))
te = ~tr; ext_y = [v[5:] for v in y[te]]
want = {"bone": "bone", "chest": "chest", "dental": "dental", "lab": "other", "other": "other"}
names = [p.replace(chr(92), "/").split("/")[-1] for p in path[te]]
for l2 in (1e-3, 1e-2, 5e-2, 2e-1):
    m = fit(Xt, yt, l2=l2); P = pred(m, X[te])
    ok = [C[p.argmax()] == want[t] for p, t in zip(P, ext_y)]
    bad = [f"{n}->{C[p.argmax()]}" for n, p, o in zip(names, P, ok) if not o]
    print(f"l2={l2:g} external {sum(ok)}/{len(ok)} wrong: {bad}", flush=True)
