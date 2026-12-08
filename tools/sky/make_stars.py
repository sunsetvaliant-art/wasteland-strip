"""0.2.142: the Yale Bright Star Catalogue (BSC5, 9096 naked-eye stars; public domain, via
github.com/brettonw/YaleBrightStarCatalog bsc5-short.json) -> assets/sky/stars.png, a lookup the sky shader draws crisp
stars from. The sky (equatorial: x RA 0, z the north pole) as a cube, each face 256 x 256 cells side by side (1536 x
256): a cell holds its brightest star: R, G where in the cell (0..255), B how bright ((7 - V) / 8.5), A its colour
temperature (log, 2500 K .. 30000 K). Empty cells are 0.
    python3 make_stars.py bsc5-short.json OUT.png"""
import json, math, re, sys
import numpy as np
from PIL import Image

R = 256
def hms(s):
    h, m, sec = [float(x) for x in re.findall(r"[\d.]+", s)]
    return (h + m / 60 + sec / 3600) * 15.0
def dms(s):
    sign = -1 if s.strip().startswith("-") else 1
    d, m, sec = [float(x) for x in re.findall(r"[\d.]+", s)]
    return sign * (d + m / 60 + sec / 3600)

stars = json.load(open(sys.argv[1]))
img = np.zeros((R, R * 6, 4), np.uint8)
best = np.full((R, R * 6), 99.0)
n = 0
for s in stars:
    if "RA" not in s or "Dec" not in s or "V" not in s: continue
    ra, de, v = math.radians(hms(s["RA"])), math.radians(dms(s["Dec"])), float(s["V"])
    k = float(s.get("K", 6000) or 6000)
    x, y, z = math.cos(de) * math.cos(ra), math.cos(de) * math.sin(ra), math.sin(de)
    ax, ay, az = abs(x), abs(y), abs(z)
    if ax >= ay and ax >= az: f, u, w = (0 if x > 0 else 1), y / ax, z / ax
    elif ay >= az: f, u, w = (2 if y > 0 else 3), x / ay, z / ay
    else: f, u, w = (4 if z > 0 else 5), x / az, y / az
    fu, fw = (u * 0.5 + 0.5) * R, (w * 0.5 + 0.5) * R
    cu, cw = min(int(fu), R - 1), min(int(fw), R - 1)
    if v >= best[cw, f * R + cu]: continue
    best[cw, f * R + cu] = v
    t = (math.log(max(k, 1000)) - math.log(2500)) / (math.log(30000) - math.log(2500))
    img[cw, f * R + cu] = [int((fu - cu) * 255), int((fw - cw) * 255), int(np.clip((7.0 - v) / 8.5, 0, 1) * 255), int(np.clip(t, 0, 1) * 255)]
    n += 1
Image.fromarray(img, "RGBA").save(sys.argv[2])
print("stars", n)
