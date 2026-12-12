"""Supplementary validation checks. Run after run_analysis.R from the project root.

This script reads development rows only. No new predictions are scored against
the final test period. The primary ranking model stays fixed.
"""
import csv
import inspect
from pathlib import Path
import numpy as np
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.preprocessing import StandardScaler
from sklearn.tree import DecisionTreeClassifier

out = Path("results")
with (out / "development_design.csv").open() as f:
    records = list(csv.DictReader(f))
train = np.array([r["split"] == "train" for r in records])
valid = ~train
assert set(r["split"] for r in records) == {"train", "valid"}
assert (train.sum(), valid.sum()) == (9480, 4313)
y = np.array([int(r["y"]) for r in records])
months = np.array([r["month"] for r in records])
assert max(months[train]) < min(months[valid]) and max(months) < "2014-07-01"
ids = np.array([r["license"] for r in records])[valid]
_, group = np.unique(ids, return_inverse=True)
cols = list(records[0])[5:]
assert len(cols) == 17 and cols[11] == "t1"
x = np.array([[float(r[c]) for c in cols] for r in records])
z = StandardScaler().fit(x[train]).transform(x)
# Trees learn their own nonlinearities. A missing wait is set to 12 and identified by U.
tree_x = np.column_stack([x[:, :11], [float(r["gap"]) for r in records]])
data = []
coef = []
def loss(p):
    p = np.clip(p, 1e-12, 1 - 1e-12)
    return -np.where(y[valid] == 1, np.log(p), np.log1p(-p))
def screen(model, setting, p, base):
    ll = loss(p)
    delta = ll - base
    sums = np.bincount(group, weights=delta-delta.mean())
    se = np.sqrt(sums @ sums * len(sums) / (len(sums)-1)) / len(delta)
    hits = []
    for m in sorted(set(months[valid])):
        here = months[valid] == m
        prob = p[here]
        obs = y[valid][here]
        cutoff = np.sort(prob)[-100]
        above = prob > cutoff
        hits.append(obs[above].sum() + (100-above.sum())*obs[prob == cutoff].mean())
    data.append(dict(model=model, setting=setting, log_loss=ll.mean(),
                     difference_vs_original=delta.mean(), paired_se=se,
                     positives_per_100=np.mean(hits)))
def logistic(weight, l1=False):
    # Same objective across scikit-learn versions. Intercept is unpenalized.
    opts = dict(solver="saga" if l1 else "lbfgs", max_iter=5000, tol=1e-7, random_state=325)
    if "alpha" in inspect.signature(LogisticRegression).parameters:
        opts.update(alpha=weight, l1_ratio=float(l1))
    else:
        opts.update(C=1/weight if weight else 1, penalty=("l1" if l1 else "l2") if weight else None)
    return LogisticRegression(**opts)
def fit(clf, features):
    clf.fit(features[train], y[train])
    if hasattr(clf, "n_iter_"):
        assert np.max(clf.n_iter_) < clf.max_iter
    return clf.predict_proba(features[valid])[:, 1]
p0 = fit(logistic(0), z[:, :11])
base = loss(p0)
screen("Logistic", "no wait", p0, base)
assert abs(base.mean() - .473478008389905) < 1e-6
# Shrink the full three-df interaction model, on a common standardized scale.
for name in ["Ridge", "Lasso"]:
    for weight in [1, 10, 50, 100, 250, 500, 1000]:
        model = logistic(weight, name == "Lasso")
        p = fit(model, z)
        screen(name, f"penalty {weight}", p, base)
        coef.append(dict(model=name, penalty=weight, **dict(zip(cols, model.coef_[0]))))
for depth in [1, 2, 3, 4, 5]:
    tree = DecisionTreeClassifier(max_depth=depth, min_samples_leaf=50, random_state=325)
    screen("Tree", f"depth {depth}", fit(tree, tree_x), base)
for leaf in [10, 25, 50, 100, 200, 400, 800, 1600]:
    forest = RandomForestClassifier(n_estimators=500, min_samples_leaf=leaf,
                                    max_features="sqrt", random_state=325, n_jobs=1)
    screen("Forest", f"minimum leaf {leaf}", fit(forest, tree_x), base)
for model in sorted({r["model"] for r in data}):
    rows = [r for r in data if r["model"] == model]
    best = min(rows, key=lambda r: r["log_loss"])
    print(best)
    for r in rows:
        r["best_in_family"] = int(r is best)
for filename, rows in [("benchmark_validation.csv", data), ("penalized_coefficients.csv", coef)]:
    with (out / filename).open("w", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(rows[0]),lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
