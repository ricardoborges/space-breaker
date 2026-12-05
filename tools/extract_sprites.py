"""Recorta assets/raw/sheet.png em sprites individuais com alpha.

Uso: python tools/extract_sprites.py
"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "assets", "raw", "sheet.png")
FX_SRC = os.path.join(ROOT, "assets", "raw", "fx_sheet.png")
OUT = os.path.join(ROOT, "assets", "sprites")
BG = np.array([0, 0, 15])

# nome: (x, y, w, h, modo)  modo: solid = objeto opaco com halo; glow = aditivo/brilho
SPRITES = {
    # blocos (linhas de cores)
    "brick_blue": (26, 39, 200, 77, "solid"),
    "brick_cyan": (240, 36, 199, 80, "solid"),
    "brick_purple": (453, 36, 199, 80, "solid"),
    "brick_green": (27, 128, 199, 76, "solid"),
    "brick_teal": (240, 128, 199, 76, "solid"),
    "brick_violet": (454, 126, 198, 78, "solid"),
    "brick_lime": (27, 217, 199, 76, "solid"),
    "brick_yellow": (240, 217, 199, 76, "solid"),
    "brick_orange": (454, 217, 198, 76, "solid"),
    "brick_red": (26, 306, 200, 76, "solid"),
    "brick_scarlet": (240, 304, 199, 78, "solid"),
    "brick_crimson": (454, 304, 198, 78, "solid"),
    "brick_stone1": (26, 396, 200, 74, "solid"),
    "brick_stone2": (241, 396, 198, 75, "solid"),
    "brick_stone3": (454, 396, 198, 75, "solid"),
    "brick_metal": (27, 485, 199, 74, "solid"),
    # bolas
    "ball_silver": (727, 58, 82, 83, "ball"),
    "ball_glass": (846, 51, 90, 95, "ball"),
    "ball_energy": (965, 51, 95, 97, "ball"),
    "ball_fire": (1090, 51, 94, 97, "ball"),
    "ball_plasma": (1214, 53, 92, 92, "ball"),
    # efeitos
    "fx_spark_blue": (728, 180, 180, 160, "glow"),
    "fx_spark_orange": (920, 180, 175, 155, "glow"),
    "fx_burst_orange": (1110, 180, 175, 150, "glow"),
    "fx_debris": (1300, 185, 200, 130, "solid"),
    # raquetes
    "paddle_silver": (709, 373, 392, 64, "solid"),
    "paddle_orange": (709, 458, 388, 67, "solid"),
    "paddle_purple": (709, 554, 392, 66, "solid"),
    "paddle_red": (709, 649, 390, 62, "solid"),
    "paddle_gold": (703, 737, 399, 71, "solid"),
    # ícones de power-up
    "pu_speed": (1158, 376, 107, 107, "solid"),
    "pu_multi": (1285, 376, 105, 108, "solid"),
    "pu_expand": (1410, 378, 106, 105, "solid"),
    "pu_shield": (1158, 504, 107, 106, "solid"),
    "pu_fire": (1285, 504, 104, 107, "solid"),
    "pu_life": (1410, 504, 106, 107, "solid"),
    "pu_laser": (1216, 635, 109, 107, "solid"),
    "pu_slow": (1354, 633, 110, 109, "solid"),
    "pu_mystery": (28, 588, 116, 99, "solid"),
    "pu_skull": (540, 589, 112, 95, "solid"),
    # diversos
    "laser_red": (295, 740, 44, 76, "glow"),
    "laser_blue": (399, 735, 43, 80, "glow"),
    "barrier": (486, 768, 144, 58, "solid"),
    "hud_bar": (26, 883, 1484, 121, "solid"),
}


# sprites do segundo sheet (fundo em degradê -> fundo local estimado)
FX_SPRITES = {
    "bolt_blue_a": (428, 6, 44, 92, "glow"), "bolt_blue_b": (494, 4, 44, 94, "glow"),
    "bolt_red_a": (428, 98, 44, 94, "glow"), "bolt_red_b": (494, 98, 44, 94, "glow"),
    "bolt_green_a": (428, 190, 44, 90, "glow"), "bolt_green_b": (494, 190, 44, 90, "glow"),
    "bolt_purple_a": (428, 276, 44, 92, "glow"), "bolt_purple_b": (494, 276, 44, 92, "glow"),
    "muzzle": (592, 612, 96, 84, "glow"),
    "impact_0": (985, 8, 90, 82, "glow"), "impact_1": (1088, 4, 96, 88, "glow"),
    "impact_2": (1204, 0, 118, 96, "glow"), "impact_3": (1325, 0, 180, 92, "glow"),
    "expl_s_0": (1018, 96, 64, 54, "glow"), "expl_s_1": (1118, 90, 76, 64, "glow"),
    "expl_s_2": (1228, 86, 94, 66, "glow"), "expl_s_3": (1376, 90, 86, 62, "glow"),
    "expl_m_0": (1014, 156, 68, 58, "glow"), "expl_m_1": (1112, 148, 92, 74, "glow"),
    "expl_m_2": (1222, 146, 116, 84, "glow"), "expl_m_3": (1392, 156, 92, 72, "glow"),
    "expl_l_0": (984, 238, 98, 98, "glow"), "expl_l_1": (1088, 226, 124, 118, "glow"),
    "expl_l_2": (1208, 220, 150, 128, "glow"), "expl_l_3": (1358, 236, 164, 108, "glow"),
    "armor_0": (823, 386, 106, 38, "rect"), "armor_1": (955, 385, 109, 40, "rect"),
    "armor_2": (1094, 384, 111, 40, "rect"), "armor_3": (1233, 383, 113, 43, "rect"),
    "debris_grey": (945, 452, 170, 56, "solid"), "debris_orange": (1165, 452, 195, 56, "glow"),
    "debris_blue": (1385, 452, 125, 56, "glow"),
    "chevron_0": (1032, 632, 76, 64, "glow"),
    "mball_0": (1148, 640, 50, 60, "solid"), "mball_1": (1210, 640, 70, 62, "glow"),
    "mball_2": (1290, 640, 100, 62, "glow"), "mball_3": (1398, 620, 112, 80, "glow"),
    "dome_0": (34, 778, 92, 40, "glow"), "dome_1": (138, 762, 90, 56, "glow"),
    "dome_2": (232, 742, 100, 76, "glow"), "dome_3": (336, 734, 106, 84, "glow"),
    "dome_4": (444, 730, 118, 88, "glow"),
    "dome_hit_0": (28, 896, 96, 56, "glow"), "dome_hit_1": (124, 878, 102, 76, "glow"),
    "dome_hit_2": (224, 870, 108, 82, "glow"), "dome_hit_3": (332, 866, 108, 86, "glow"),
    "dome_hit_4": (444, 872, 114, 80, "glow"),
    "freeze_0": (616, 764, 52, 50, "glow"), "freeze_1": (686, 760, 58, 54, "glow"),
    "freeze_2": (758, 738, 80, 70, "glow"), "freeze_3": (843, 736, 90, 72, "glow"),
    "freeze_4": (933, 734, 104, 76, "glow"),
    "plus_0": (645, 938, 48, 42, "glow"), "plus_1": (748, 908, 84, 78, "glow"),
    "plus_2": (872, 904, 100, 86, "glow"),
    "ring_0": (1126, 772, 34, 34, "glow"), "ring_1": (1186, 756, 52, 58, "glow"),
    "ring_2": (1260, 746, 70, 74, "glow"), "ring_3": (1340, 740, 80, 84, "glow"),
    "ring_4": (1420, 736, 94, 94, "glow"),
    "warp_0": (1092, 900, 76, 76, "glow"), "warp_1": (1182, 890, 86, 88, "glow"),
    "warp_2": (1272, 870, 116, 118, "glow"), "warp_3": (1390, 850, 132, 138, "glow"),
}


def local_background(img):
    small = img[::8, ::8]
    bg = np.stack([ndimage.median_filter(small[..., c], size=25) for c in range(3)], -1)
    bg = np.repeat(np.repeat(bg, 8, 0), 8, 1)[:img.shape[0], :img.shape[1]]
    return bg


def key_alpha(rgb, mode, bg=None):
    global BG
    saved = BG
    if bg is not None:
        BG = bg
    try:
        return _key_alpha(rgb, mode)
    finally:
        BG = saved


def _key_alpha(rgb, mode):
    lum = np.clip(rgb - BG, 0, 255).max(axis=2)
    if mode == "rect":
        # bloco opaco com cantos chanfrados
        h, w = lum.shape
        yy, xx = np.mgrid[0:h, 0:w]
        c = h * 0.2
        dx = np.minimum(xx, w - 1 - xx)
        dy = np.minimum(yy, h - 1 - yy)
        alpha = np.clip((dx + dy - c) * 255, 0, 255).astype(float)
        return np.dstack([rgb, alpha]).astype(np.uint8)
    if mode == "ball":
        h, w = lum.shape
        yy, xx = np.mgrid[0:h, 0:w]
        d = np.hypot(xx - (w - 1) / 2, yy - (h - 1) / 2)
        r = min(w, h) / 2 - 3
        alpha = np.clip((r - d) * 120, 0, 255)
    elif mode == "glow":
        alpha = np.clip((lum - 6) * 1.25, 0, 255)
    else:
        core = ndimage.binary_closing(lum > 38, iterations=3)
        core = ndimage.binary_fill_holes(core)
        core = ndimage.binary_erosion(core, iterations=1)
        halo = np.clip((lum - 14) * 2.5, 0, 255)
        alpha = np.where(core, 255, halo)
        alpha = ndimage.gaussian_filter(alpha, 0.6)
        alpha = np.where(core, 255, alpha)
    a = np.maximum(alpha, 1) / 255.0
    col = np.clip((rgb - BG * (1 - a[..., None])) / a[..., None], 0, 255)
    return np.dstack([col, alpha]).astype(np.uint8)


def clean_hud(sheet):
    # apaga textos/bolinhas do HUD copiando uma coluna limpa do interior
    clean_col = sheet[900:990, 600:601].copy()
    for x0, x1 in [(70, 362), (668, 872), (1262, 1462)]:
        sheet[900:990, x0:x1] = np.repeat(clean_col, x1 - x0, axis=1)


def main():
    os.makedirs(OUT, exist_ok=True)
    sheet = np.array(Image.open(SRC).convert("RGB")).astype(float)
    clean_hud(sheet)
    for name, (x, y, w, h, mode) in SPRITES.items():
        crop = sheet[y:y + h, x:x + w]
        Image.fromarray(key_alpha(crop, mode)).save(os.path.join(OUT, name + ".png"))
    fx = np.array(Image.open(FX_SRC).convert("RGB")).astype(float)
    fx_bg = local_background(fx)
    for name, (x, y, w, h, mode) in FX_SPRITES.items():
        crop = fx[y:y + h, x:x + w]
        bg = fx_bg[y:y + h, x:x + w] + (6 if mode == "solid" else 16)
        Image.fromarray(key_alpha(crop, mode, bg)).save(os.path.join(OUT, name + ".png"))
    make_magnet_icon()
    print("ok", len(SPRITES) + len(FX_SPRITES) + 1, "sprites ->", OUT)


def make_magnet_icon():
    """Ícone de ímã: moldura de power-up azul + ímã desenhado."""
    from PIL import ImageDraw, ImageFilter
    base = Image.open(os.path.join(OUT, "pu_shield.png")).convert("RGBA")
    w, h = base.size
    arr = np.array(base)
    # limpa o símbolo do centro preenchendo com a cor do fundo do botão
    inner = arr[int(h * 0.2):int(h * 0.8), int(w * 0.2):int(w * 0.8)]
    fill = np.median(arr[int(h * 0.16):int(h * 0.2), int(w * 0.3):int(w * 0.7)].reshape(-1, 4), axis=0)
    inner[:] = fill.astype(np.uint8)
    icon = Image.fromarray(arr)
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy, r, t = w / 2, h * 0.44, w * 0.2, w * 0.1
    box = [cx - r, cy - r, cx + r, cy + r]
    d.arc(box, 180, 360, fill=(235, 50, 70, 255), width=int(t))
    d.rectangle([cx - r, cy, cx - r + t, cy + r * 0.9], fill=(235, 50, 70, 255))
    d.rectangle([cx + r - t, cy, cx + r, cy + r * 0.9], fill=(235, 50, 70, 255))
    d.rectangle([cx - r, cy + r * 0.9, cx - r + t, cy + r * 1.35], fill=(225, 230, 240, 255))
    d.rectangle([cx + r - t, cy + r * 0.9, cx + r, cy + r * 1.35], fill=(225, 230, 240, 255))
    glow = layer.filter(ImageFilter.GaussianBlur(5))
    icon.alpha_composite(glow)
    icon.alpha_composite(layer)
    icon.save(os.path.join(OUT, "pu_magnet.png"))


if __name__ == "__main__":
    main()
