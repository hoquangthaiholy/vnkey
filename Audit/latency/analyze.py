"""Ghép thời điểm phím (VNKey --latency) với thời điểm chữ hiện ra (trang thử hoặc mẫu đọc qua Trợ năng).
analyze.py <phím.json> [<trang.json>]. Độ trễ của một phím: từ lúc phát tới lần đầu ô có đúng chữ mong đợi sau phím đó
hoặc sau một phím muộn hơn trong cùng đợt. "sai cuối": chữ lúc kết thúc đợt khác chữ mong đợi."""
import json, sys, statistics as st, collections
k = json.load(open(sys.argv[1])); keys = k.get("keys", [])
if not keys: sys.exit("không có phím: " + k.get("note", "?"))
ev = json.load(open(sys.argv[2]))["log"] if len(sys.argv) > 2 else k["samples"]
ev = [e for e in ev if e["type"] == "input"]
norm = (lambda s: s.replace("\n", "").rstrip().lower()) if len(sys.argv) <= 2 else (lambda s: s)  # Outlook tự viết hoa đầu câu
runs = collections.OrderedDict()
for x in keys: runs.setdefault((x["run"], ), []).append(x)
groups = collections.OrderedDict()
order = []
for x in keys:
    if not order or order[-1][0]["run"] != x["run"]: order.append([])
    order[-1].append(x)
for r in order:
    end = r[-1]["t"] + 550
    vals = [e for e in ev if r[0]["t"] <= e["t"] <= end]
    lat, fix, miss = [], [], 0
    for i, x in enumerate(r):
        wants = {norm(y["want"]) for y in r[i:]}
        hit = next((e for e in vals if e["t"] >= x["t"] and norm(e["value"]) in wants), None)
        if hit is None: miss += 1; continue
        d = hit["t"] - x["t"]; lat.append(d)
        if x["fix"]: fix.append(d)
    final = norm(vals[-1]["value"]) if vals else ""
    ok = final == norm(r[-1]["want"])
    g = groups.setdefault(r[0]["run"].split("#")[0], dict(lat=[], fix=[], miss=0, ok=0, n=0, bad=[]))
    g["lat"] += lat; g["fix"] += fix; g["miss"] += miss; g["ok"] += ok; g["n"] += 1
    if not ok: g["bad"].append((final, r[-1]["want"]))
def q(a, p): a = sorted(a); return a[min(len(a) - 1, int(p * len(a)))] if a else float("nan")
print(k.get("note"), "role=" + k.get("role", "?"))
print(f"{'đợt':<14}{'phím':>5}{'p50':>7}{'p95':>7}{'max':>7} | {'sửa dấu':>7}{'p50':>7}{'p95':>7}{'max':>7} | đúng cuối")
for n, g in groups.items():
    print(f"{n:<14}{len(g['lat']):>5}{q(g['lat'],.5):7.1f}{q(g['lat'],.95):7.1f}{q(g['lat'],1):7.1f} | {len(g['fix']):>7}{q(g['fix'],.5):7.1f}{q(g['fix'],.95):7.1f}{q(g['fix'],1):7.1f} | {g['ok']}/{g['n']}" + (f" thiếu {g['miss']}" if g["miss"] else ""))
    for a, b in g["bad"][:2]: print("    ra  ", repr(a[-60:])); print("    cần ", repr(b[-60:]))
