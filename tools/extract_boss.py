"""Recorta os sprite sheets dos chefes (assets/raw/boss_*.png) em sprites com alpha.

Cada linha do sheet é descrita por uma região; os quadros são separados
automaticamente pela projeção horizontal dos pixels "acesos".

Uso: python tools/extract_boss.py [--preview]
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "assets", "raw")
OUT = os.path.join(ROOT, "assets", "sprites", "boss")

# prefixo: (x0, y0, x1, y1, quadros, modo)
SHEETS = {
    "boss_nucleo.png": ("b0", {
        "idle": (165, 50, 1530, 186, 8, "solid"),
        "charge": (165, 194, 1530, 330, 8, "solid"),
        "attack": (165, 338, 1062, 468, 6, "solid"),
        "turret": (150, 476, 1066, 566, 6, "solid", 90),
        "proj": (1092, 380, 1530, 456, 5, "glow"),
        "dmg": (155, 708, 775, 838, 3, "solid"),
        "expl": (800, 758, 1530, 842, 8, "glow", 110),
        "part": (165, 868, 782, 992, 7, "solid"),
        "shit": (1090, 612, 1530, 700, 5, "glow"),
        "aux": (795, 900, 1530, 994, 7, "glow", 110),
    }),
    "boss_navemae.png": ("b1", {
        "idle": (185, 60, 1530, 172, 8, "solid"),
        "charge": (185, 182, 1530, 296, 8, "solid"),
        "attack": (185, 304, 1530, 434, 8, "solid"),
        "turret": (175, 444, 978, 532, 7, "solid"),
        "proj": (1004, 472, 1530, 534, 5, "glow", 80),
        "wing": (185, 543, 1530, 658, 7, "solid"),
        "dmg": (180, 666, 822, 792, 3, "solid"),
        "expl": (838, 728, 1530, 802, 8, "glow", 110),
        "part": (155, 836, 812, 978, 6, "solid", 90),
        "aux": (835, 862, 1530, 978, 6, "glow"),
    }),
    "boss_cruzador.png": ("b2", {
        "idle": (238, 76, 1770, 168, 8, "solid"),
        "charge": (238, 176, 1770, 270, 8, "solid"),
        "attack": (238, 280, 1770, 392, 8, "solid"),
        "turret": (240, 398, 1222, 478, 8, "solid"),
        "proj": (1248, 424, 1762, 472, 6, "glow", 80),
        "wing": (238, 484, 1770, 574, 8, "solid"),
        "dmg": (238, 578, 1052, 684, 3, "solid"),
        "expl": (1075, 634, 1765, 696, 8, "glow", 110),
        "part": (268, 722, 1012, 848, 7, "solid"),
        "aux": (1040, 744, 1765, 850, 6, "glow", 110),
    }),
}

THRESH = 34


def lum_of(rgb, bg):
    return np.clip(rgb - bg, 0, 255).max(axis=2)


def split_frames(mask, count):
    cols = mask.any(axis=0)
    runs = []
    x = 0
    w = len(cols)
    while x < w:
        if cols[x]:
            s = x
            while x < w and cols[x]:
                x += 1
            runs.append([s, x])
        else:
            x += 1
    # junta os menores vãos até sobrar o número esperado de quadros
    while len(runs) > count:
        gaps = [runs[i + 1][0] - runs[i][1] for i in range(len(runs) - 1)]
        # prefere fundir pedaços pequenos (faíscas soltas)
        sizes = [r[1] - r[0] for r in runs]
        score = [gaps[i] - 0.15 * min(sizes[i], sizes[i + 1]) for i in range(len(gaps))]
        i = int(np.argmin(score))
        runs[i][1] = runs[i + 1][1]
        del runs[i + 1]
    return runs


def key(rgb, bg, mode):
    lum = lum_of(rgb, bg)
    if mode == "glow":
        alpha = np.clip((lum - 8) * 1.3, 0, 255)
    else:
        core = ndimage.binary_closing(lum > THRESH, iterations=3)
        core = ndimage.binary_fill_holes(core)
        core = ndimage.binary_opening(core, iterations=1)
        core = ndimage.binary_erosion(core, iterations=1)
        halo = np.clip((lum - 14) * 2.2, 0, 255)
        alpha = np.where(core, 255, halo)
        alpha = ndimage.gaussian_filter(alpha, 0.7)
        alpha = np.where(core, 255, alpha)
    a = np.maximum(alpha, 1) / 255.0
    col = np.clip((rgb - bg * (1 - a[..., None])) / a[..., None], 0, 255)
    return np.dstack([col, alpha]).astype(np.uint8)


def main():
    preview = "--preview" in sys.argv
    os.makedirs(OUT, exist_ok=True)
    total = 0
    problems = []
    tiles = []
    for fname, (pfx, rows) in SHEETS.items():
        img = np.array(Image.open(os.path.join(RAW, fname)).convert("RGB")).astype(float)
        for row, spec in rows.items():
            x0, y0, x1, y1, count, mode = spec[:6]
            split_t = spec[6] if len(spec) > 6 else (THRESH if mode == "solid" else 40)
            reg = img[y0:y1, x0:x1]
            bg = np.median(reg.reshape(-1, 3), axis=0)
            lum = lum_of(reg, bg)
            mask = ndimage.binary_opening(lum > split_t, iterations=1)
            runs = split_frames(mask, count)
            # recorte vertical/padding usa a máscara mais sensível
            mask = ndimage.binary_opening(lum > min(split_t, 40), iterations=1)
            if len(runs) != count:
                problems.append(f"{pfx}_{row}: {len(runs)} quadros (esperado {count})")
            for i, (a, b) in enumerate(runs):
                pad = 6
                sub = mask[:, max(0, a - 10):b + 10]
                ys = np.where(sub.any(axis=1))[0]
                ya, yb = max(0, ys[0] - pad), min(mask.shape[0], ys[-1] + 1 + pad)
                grow = 0 if split_t <= 40 else 10
                xa, xb = max(0, a - pad - grow), min(mask.shape[1], b + pad + grow)
                crop = reg[ya:yb, xa:xb]
                out = key(crop, bg + (4 if mode == "solid" else 12), mode)
                name = f"{pfx}_{row}_{i}.png"
                Image.fromarray(out).save(os.path.join(OUT, name))
                tiles.append((name, out))
                total += 1
    print("ok", total, "sprites ->", OUT)
    for p in problems:
        print("  AVISO", p)
    if preview:
        cell = 120
        per = 16
        rows_n = (len(tiles) + per - 1) // per
        sheet = Image.new("RGBA", (per * cell, rows_n * cell), (40, 0, 60, 255))
        for k, (name, arr) in enumerate(tiles):
            im = Image.fromarray(arr)
            im.thumbnail((cell - 4, cell - 4))
            sheet.alpha_composite(im, ((k % per) * cell + 2, (k // per) * cell + 2))
        sheet.save(os.path.join(ROOT, "build", "boss_preview.png"))


if __name__ == "__main__":
    main()
