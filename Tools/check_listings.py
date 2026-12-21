#!/usr/bin/env python3
"""Checks AppStore/listings.json against App Store Connect limits and flags keywords repeated from the name or subtitle."""
import json, re, sys
from pathlib import Path

LIMITS = {"name": 30, "subtitle": 30, "promo": 170, "keywords": 100, "description": 4000}
data = json.loads((Path(__file__).parent.parent / "AppStore/listings.json").read_text())
ok = True
for loc, f in data["locales"].items():
    row = []
    for k, lim in LIMITS.items():
        n = len(f[k]); row.append(f"{k} {n}/{lim}")
        if n > lim: ok = False; row[-1] += " TOO LONG"
    title = (f["name"] + " " + f["subtitle"]).lower()
    dup = [w for w in f["keywords"].split(",") if w and w.lower() in title]
    if dup: row.append(f"repeats {dup}")
    if re.search(r",\s", f["keywords"]): row.append("space after comma")
    print(f"{loc:8} " + " · ".join(row))
sys.exit(0 if ok else 1)
