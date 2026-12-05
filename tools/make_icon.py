"""Gera o ícone do jogo a partir dos sprites (blocos, bola de energia, raquete).

Saídas (assets/icon/):
  icon_1024.png               ícone completo (cantos arredondados) — ícone do projeto
  icon_192.png                ícone legado do Android
  adaptive_foreground.png     camada da frente do ícone adaptativo (432x432, transparente)
  adaptive_background.png     camada de fundo do ícone adaptativo (432x432)
  adaptive_monochrome.png     silhueta para ícones temáticos (Android 13+)

Uso: python tools/make_icon.py
"""
import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SPR = os.path.join(ROOT, "assets", "sprites")
OUT = os.path.join(ROOT, "assets", "icon")
S = 1024
C = S / 2
BALL = (668, 640)
PAD = (470, 840)


def spr(name, width):
    im = Image.open(os.path.join(SPR, name + ".png")).convert("RGBA")
    h = round(im.height * width / im.width)
    return im.resize((round(width), h), Image.LANCZOS)


def paste_c(dst, im, cx, cy):
    dst.alpha_composite(im, (round(cx - im.width / 2), round(cy - im.height / 2)))


def add_glow(base, cx, cy, rx, ry, color, strength):
    """Brilho aditivo (gaussiano) — base é RGBA float [0..1] HxWx4."""
    yy, xx = np.mgrid[0:S, 0:S]
    g = np.exp(-(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)) * strength
    for i in range(3):
        base[..., i] += g * color[i]
    base[..., 3] = np.maximum(base[..., 3], np.clip(g * 1.4, 0, 1))


def background():
    bg = Image.open(os.path.join(ROOT, "assets", "background.png")).convert("RGB")
    # recorte quadrado na região da nebulosa (parte de cima do fundo)
    side = int(bg.width * 0.9)
    x0 = (bg.width - side) // 2
    bg = bg.crop((x0, int(bg.height * 0.05), x0 + side, int(bg.height * 0.05) + side)).resize((S, S), Image.LANCZOS)
    bg = bg.filter(ImageFilter.GaussianBlur(4))
    a = np.asarray(bg).astype(float) / 255.0 * 0.5
    yy, xx = np.mgrid[0:S, 0:S]
    r = np.hypot(xx - C, yy - C * 1.05) / C
    # brilho central azul/violeta + vinheta
    a[..., 0] += 0.20 * np.exp(-(r / 0.55) ** 2)
    a[..., 1] += 0.10 * np.exp(-(r / 0.55) ** 2)
    a[..., 2] += 0.42 * np.exp(-(r / 0.6) ** 2)
    a *= (1.0 - 0.55 * np.clip(r - 0.45, 0, 1))[..., None]
    out = np.dstack([np.clip(a, 0, 1), np.ones((S, S))])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def foreground():
    fg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    # brilho atrás dos blocos (aditivo, desenhado como camada própria)
    glow = np.zeros((S, S, 4))
    add_glow(glow, C, 350, 380, 170, (0.25, 0.45, 1.0), 0.5)
    add_glow(glow, BALL[0], BALL[1], 150, 150, (0.3, 0.8, 1.0), 1.0)
    add_glow(glow, PAD[0], PAD[1] + 10, 280, 70, (1.0, 0.5, 0.15), 0.7)
    fg.alpha_composite(Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8), "RGBA"))

    # blocos: 3 fileiras (ciano, violeta, laranja) — um deles estilhaçado
    bw, gap = 206, 14
    rows = [("brick_cyan", "brick_blue", "brick_cyan"),
            ("brick_purple", "brick_crimson", "brick_purple"),
            ("brick_orange", "brick_scarlet", None)]
    y = 250
    for row in rows:
        for i, name in enumerate(row):
            cx = C + (i - 1) * (bw + gap)
            if name:
                paste_c(fg, spr(name, bw), cx, y)
        y += 104
    broken = (C + (bw + gap), 250 + 2 * 104)

    # rastro da bola: da raquete até a bola, laranja -> ciano
    trail = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(trail)
    p0, p1, p2 = (PAD[0] - 60, PAD[1] - 20), (PAD[0] + 30, BALL[1] - 10), BALL
    n = 60
    for k in range(n):
        t = k / (n - 1)
        x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
        yv = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        col = (int(255 * (1 - t) + 60 * t), int(140 * (1 - t) + 210 * t), int(40 * (1 - t) + 255 * t))
        r = 8 + 34 * t
        d.ellipse((x - r, yv - r, x + r, yv + r), fill=col + (int(90 + 165 * t),))
    trail = trail.filter(ImageFilter.GaussianBlur(7))
    fg.alpha_composite(trail)
    fg.alpha_composite(trail)

    # estilhaços do bloco quebrado
    shards = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(shards)
    rnd = np.random.default_rng(7)
    for _ in range(9):
        ang = rnd.uniform(-2.6, -0.3)
        dist = rnd.uniform(40, 150)
        cx = broken[0] + math.cos(ang) * dist
        cy = broken[1] + math.sin(ang) * dist * 0.8
        sz = rnd.uniform(12, 26)
        rot = rnd.uniform(0, math.pi)
        pts = [(cx + math.cos(rot + a) * sz * f, cy + math.sin(rot + a) * sz * f)
               for a, f in ((0, 1.0), (1.9, 0.6), (3.3, 0.9), (4.6, 0.5))]
        d.polygon(pts, fill=(255, 140, 60, 255) if rnd.random() < 0.5 else (140, 230, 255, 255))
    glow_s = shards.filter(ImageFilter.GaussianBlur(6))
    fg.alpha_composite(glow_s)
    fg.alpha_composite(shards)
    spark = spr("fx_spark_orange", 260)
    paste_c(fg, spark, broken[0] - 6, broken[1])

    # raquete e bola
    paste_c(fg, spr("paddle_orange", 440), PAD[0], PAD[1])
    fg.alpha_composite(plasma_ball(BALL, 74))
    return fg


def plasma_ball(c, r):
    """Esfera de energia: núcleo branco, anel ciano e halo."""
    yy, xx = np.mgrid[0:S, 0:S]
    d = np.hypot(xx - c[0], yy - c[1]) / r
    core = np.clip(1.15 - d, 0, 1) ** 0.6
    hi = np.exp(-(((xx - (c[0] - r * 0.3)) ** 2 + (yy - (c[1] - r * 0.35)) ** 2) / (r * 0.28) ** 2))
    ring = np.exp(-((d - 0.92) / 0.08) ** 2)
    halo = np.exp(-((d - 1.0) / 0.45) ** 2) * (d > 0.9)
    rgb = np.zeros((S, S, 3))
    white = np.exp(-(d / 0.45) ** 2)
    rgb[..., 0] = 0.25 * core + 0.6 * hi + 0.5 * ring + 0.15 * halo + 0.75 * white
    rgb[..., 1] = 0.75 * core + 0.6 * hi + 0.95 * ring + 0.6 * halo + 0.4 * white
    rgb[..., 2] = 1.00 * core + 0.6 * hi + 1.0 * ring + 1.0 * halo
    shade = np.clip(1.0 - 0.55 * np.clip((xx - c[0]) + (yy - c[1]), 0, None) / (r * 1.4), 0.6, 1)
    rgb *= np.where(d < 1, shade, 1)[..., None]
    a = np.clip(np.maximum(np.where(d < 1, 1.0, 0.0), np.clip(halo * 0.8 + ring, 0, 1)), 0, 1)
    out = np.dstack([np.clip(rgb, 0, 1), a])
    return Image.fromarray((out * 255).astype(np.uint8), "RGBA")


def rounded(im, radius):
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, im.width - 1, im.height - 1), radius, fill=255)
    out = im.copy()
    out.putalpha(mask)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    bg = background()
    fg = foreground()
    full = bg.copy()
    full.alpha_composite(fg)
    # borda neon sutil no ícone completo
    d = ImageDraw.Draw(full)
    d.rounded_rectangle((10, 10, S - 11, S - 11), 200, outline=(80, 190, 255, 160), width=8)
    icon = rounded(full, 210)
    icon.save(os.path.join(OUT, "icon_1024.png"))
    icon.resize((192, 192), Image.LANCZOS).save(os.path.join(OUT, "icon_192.png"))
    # ícone adaptativo: o launcher recorta; o conteúdo cabe no círculo central (66%)
    bg.resize((432, 432), Image.LANCZOS).save(os.path.join(OUT, "adaptive_background.png"))
    fgs = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    small = fg.resize((int(S * 0.72), int(S * 0.72)), Image.LANCZOS)
    fgs.alpha_composite(small, ((S - small.width) // 2, (S - small.height) // 2))
    fgs.resize((432, 432), Image.LANCZOS).save(os.path.join(OUT, "adaptive_foreground.png"))
    # monocromático (ícones temáticos do Android 13+): silhueta dos blocos, bola e raquete
    m = fgs.resize((432, 432), Image.LANCZOS)
    alpha = np.asarray(m)[..., 3].astype(float) / 255.0
    alpha = np.clip((alpha - 0.35) * 2.5, 0, 1)
    mono = np.dstack([np.ones_like(alpha), np.ones_like(alpha), np.ones_like(alpha), alpha])
    Image.fromarray((mono * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "adaptive_monochrome.png"))
    print("ok ->", OUT)


if __name__ == "__main__":
    main()
