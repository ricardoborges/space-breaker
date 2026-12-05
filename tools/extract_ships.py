"""Recorta as naves inimigas de assets/raw/enemy_ships.png em sprites com alpha.

Usa o retrato grande de cada nave (coluna da esquerda) e alguns elementos extras
(projéteis, mina, explosões). Saída: assets/sprites/ships/

Uso: python tools/extract_ships.py [--preview]
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from extract_boss import key, lum_of  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "raw", "enemy_ships.png")
OUT = os.path.join(ROOT, "assets", "sprites", "ships")

# nome: (x0, y0, x1, y1, modo)
SPRITES = {
    "ship_skirmisher": (16, 92, 140, 180, "solid"),
    "ship_interceptor": (16, 194, 140, 282, "solid"),
    "ship_tank": (16, 294, 140, 378, "solid"),
    "ship_drone": (16, 392, 140, 470, "solid"),
    "ship_sentinel": (16, 482, 140, 560, "solid"),
    "ship_bomber": (16, 572, 140, 655, "solid"),
    "ship_hunter": (16, 667, 140, 750, "solid"),
    "ship_corvette": (16, 760, 140, 855, "solid"),
    "shot_blue": (196, 922, 280, 958, "glow"),
    "shot_purple": (278, 922, 360, 958, "glow"),
    "shot_orange": (356, 922, 424, 958, "glow"),
    "shot_orb": (452, 920, 494, 960, "glow"),
    "mine": (552, 912, 612, 968, "solid"),
    "boom_orange": (1132, 905, 1208, 980, "glow"),
    "boom_blue": (1212, 905, 1288, 980, "glow"),
    "boom_purple": (1280, 905, 1352, 980, "glow"),
    "boom_red": (1352, 905, 1436, 980, "glow"),
}


def isolate(reg, bg, mode):
    """Mantém só o objeto principal (maior componente + vizinhança), descartando bordas de painel."""
    lum = lum_of(reg, bg)
    mask = lum > (34 if mode == "solid" else 40)
    # remove linhas finas (bordas dos painéis): só sobra o que tem 5+ px de altura
    mask = ndimage.binary_opening(mask, structure=np.ones((5, 1), bool))
    lab, n = ndimage.label(ndimage.binary_dilation(mask, iterations=3))
    if n == 0:
        return reg, np.ones(lum.shape, bool)
    sizes = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
    keep = lab == (int(np.argmax(sizes)) + 1)
    keep = ndimage.binary_dilation(keep, iterations=6)
    # o brilho pode tocar a borda do painel: corta linhas finas que restarem no halo
    thin = (lum > 34) & ~ndimage.binary_opening(lum > 34, structure=np.ones((5, 1), bool))
    keep &= ~ndimage.binary_dilation(thin, iterations=1) | ndimage.binary_dilation(mask, iterations=2)
    return reg, keep


def main():
    os.makedirs(OUT, exist_ok=True)
    img = np.array(Image.open(SRC).convert("RGB")).astype(float)
    tiles = []
    for name, (x0, y0, x1, y1, mode) in SPRITES.items():
        reg = img[y0:y1, x0:x1]
        # fundo: mediana da borda da região (evita contaminar com o objeto)
        border = np.concatenate([reg[:3].reshape(-1, 3), reg[-3:].reshape(-1, 3),
                                 reg[:, :3].reshape(-1, 3), reg[:, -3:].reshape(-1, 3)])
        bg = np.median(border, axis=0)
        reg, keep = isolate(reg, bg, mode)
        out = key(reg, bg + (4 if mode == "solid" else 12), mode)
        out[..., 3] = np.where(keep, out[..., 3], 0)
        ys, xs = np.where(out[..., 3] > 8)
        out = out[max(0, ys.min() - 2):ys.max() + 3, max(0, xs.min() - 2):xs.max() + 3]
        Image.fromarray(out).save(os.path.join(OUT, name + ".png"))
        tiles.append((name, out))
    print("ok", len(tiles), "sprites ->", OUT)
    if "--preview" in sys.argv:
        cell = 140
        sheet = Image.new("RGBA", (len(tiles) * cell, cell), (40, 0, 60, 255))
        for k, (name, arr) in enumerate(tiles):
            im = Image.fromarray(arr)
            im.thumbnail((cell - 6, cell - 6))
            sheet.alpha_composite(im, (k * cell + 3, 3))
        sheet.save(os.path.join(ROOT, "build", "ships_preview.png"))


if __name__ == "__main__":
    main()
