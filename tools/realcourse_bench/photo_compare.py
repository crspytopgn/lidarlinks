#!/usr/bin/env python3
"""Dev tool: puts the satellite picture of the real place beside a
hole_map.gd map, cell for cell, north up:
    python3 -I tools/realcourse_bench/photo_compare.py map.png out.jpg
reads map.png.json (the map's geo corners). The picture is Esri World
Imagery, fetched for the check only and cached in /tmp/rc/esri_cache;
never shipped."""
import json
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import look_check as lc  # noqa: E402


def main():
    src, out = sys.argv[1], sys.argv[2]
    meta = json.load(open(src + ".json"))
    m = Image.open(src).convert("RGB")
    w, h = meta["w"], meta["h"]
    c = meta["corners"]
    u = np.linspace(0, 1, w)[None, :].repeat(h, 0)
    v = np.linspace(0, 1, h)[:, None].repeat(w, 1)
    la = c["00"][0] * (1 - u) * (1 - v) + c["10"][0] * u * (1 - v) + c["01"][0] * (1 - u) * v + c["11"][0] * u * v
    lo = c["00"][1] * (1 - u) * (1 - v) + c["10"][1] * u * (1 - v) + c["01"][1] * (1 - u) * v + c["11"][1] * u * v
    zoom = 18
    while True:
        n = 2 ** zoom
        tx = (lo + 180.0) / 360.0 * n
        ty = (1.0 - np.arcsinh(np.tan(np.radians(la))) / np.pi) / 2.0 * n
        x0, x1, y0, y1 = int(tx.min()), int(tx.max()), int(ty.min()), int(ty.max())
        if (x1 - x0 + 1) * (y1 - y0 + 1) <= 400:
            break
        zoom -= 1
    mosaic = Image.new("RGB", ((x1 - x0 + 1) * 256, (y1 - y0 + 1) * 256))
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            try:
                mosaic.paste(lc.fetch(zoom, x, y), ((x - x0) * 256, (y - y0) * 256))
            except Exception as e:  # noqa: BLE001
                print(f"tile {zoom}/{x}/{y}: {e}")
    mo = np.asarray(mosaic)
    px = np.clip(((tx - x0) * 256).astype(int), 0, mo.shape[1] - 1)
    py = np.clip(((ty - y0) * 256).astype(int), 0, mo.shape[0] - 1)
    photo = Image.fromarray(mo[py, px])
    mp = m
    # North up: flip each so latitude rises upwards and longitude rightwards.
    if c["01"][0] > c["00"][0]:
        photo = photo.transpose(Image.FLIP_TOP_BOTTOM)
        mp = mp.transpose(Image.FLIP_TOP_BOTTOM)
    if c["10"][1] < c["00"][1]:
        photo = photo.transpose(Image.FLIP_LEFT_RIGHT)
        mp = mp.transpose(Image.FLIP_LEFT_RIGHT)
    both = Image.new("RGB", (w * 2 + 8, h), (255, 255, 255))
    both.paste(photo, (0, 0))
    both.paste(mp, (w + 8, 0))
    both.save(out, quality=88)
    print(out, both.size, "zoom", zoom)


if __name__ == "__main__":
    main()
