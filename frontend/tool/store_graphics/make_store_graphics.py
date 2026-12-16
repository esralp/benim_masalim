"""Senin Masalın: Play Store simgesi (512x512) ve tanıtım görseli (1024x500), gece mavisi ve hilal teması.

Uygulamanın kendi çizimleri kullanılır (ayıcık, masal kitabı, logo). Netlik için:
  - zemin (gök, hilal, yıldızlar, ışık) 2 kat büyük çizilip küçültülür (pürüzsüz kenarlar),
  - çizimler kaynak dosyadan DOĞRUDAN son boyuta küçültülür (büyütüp küçültmek bulanıklaştırır) ve
    hafifçe keskinleştirilir.

Kullanım: python make_store_graphics.py <frontend klasörü> <çıktı klasörü>
Çıktılar: simge-512.png (Play simgesi), simge-1024.png, tanitim-1024x500.png (Play tanıtım görseli)
"""
import math
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

FRONT, OUT = sys.argv[1], sys.argv[2]

SKY_IN = "#4B6DB2"   # merkez (gece mavisi; eskisi mor #6A4BB3)
SKY_OUT = "#112145"  # kenar (eskisi mor #1E1245)
GOLD = (255, 214, 120)
RAY = (255, 200, 100)
CREAM = (255, 236, 196)
SS = 2  # zemin bu kat büyük çizilir


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)


def trimmed(path, threshold=24):
    im = Image.open(f"{FRONT}/{path}").convert("RGBA")
    a = np.array(im.split()[3])
    ys, xs = np.where(a > threshold)
    return im.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))


BEAR = trimmed("assets/images/waving_bear.webp")
BOOK = trimmed("assets/images/kitap.webp")
LOGO = trimmed("assets/images/logo.webp")


def sharp_scaled(im, height=None, width=None, amount=70):
    """Kaynaktan doğrudan istenen boyuta küçültür, renkleri hafifçe keskinleştirir (saydamlık korunur)."""
    if height:
        width = round(im.width * height / im.height)
    else:
        height = round(im.height * width / im.width)
    small = im.resize((width, height), Image.LANCZOS)
    r, g, b, a = small.split()
    sharp = Image.merge("RGB", (r, g, b)).filter(ImageFilter.UnsharpMask(radius=1.0, percent=amount, threshold=2))
    out = sharp.convert("RGBA")
    out.putalpha(a)
    return out


# ─── ZEMİN PARÇALARI (w, h: piksel) ───

def radial_bg(w, h, cx, cy, radius, inner, outer):
    y, x = np.mgrid[0:h, 0:w]
    d = np.clip(np.hypot(x - cx, y - cy) / radius, 0, 1) ** 1.2
    img = rgb(inner)[None, None, :] * (1 - d[..., None]) + rgb(outer)[None, None, :] * d[..., None]
    return Image.fromarray(img.astype(np.uint8), "RGB").convert("RGBA")


def glow(w, h, cx, cy, radius, color=GOLD, strength=0.85):
    y, x = np.mgrid[0:h, 0:w]
    d = np.clip(np.hypot(x - cx, y - cy) / radius, 0, 1)
    layer = np.zeros((h, w, 4), np.uint8)
    layer[..., 0], layer[..., 1], layer[..., 2] = color
    layer[..., 3] = (strength * (1 - d) ** 2.2 * 255).astype(np.uint8)
    return Image.fromarray(layer, "RGBA")


def rays(w, h, cx, cy, reach, strength=0.45, count=9, spread=0.075, color=RAY):
    """Kaynaktan yukarı doğru yayılan, kenara doğru sönen altın ışık huzmeleri."""
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    start, end = -math.pi * 0.95, -math.pi * 0.05
    for i in range(count):
        a = start + (end - start) * (i + 0.5) / count
        L = reach * 1.6
        d.polygon([(cx, cy), (cx + math.cos(a - spread) * L, cy + math.sin(a - spread) * L),
                   (cx + math.cos(a + spread) * L, cy + math.sin(a + spread) * L)], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(reach * 0.024))
    y, x = np.mgrid[0:h, 0:w]
    fall = np.clip(1 - np.hypot(x - cx, y - cy) / reach, 0, 1) ** 1.6
    layer = np.zeros((h, w, 4), np.uint8)
    layer[..., 0], layer[..., 1], layer[..., 2] = color
    layer[..., 3] = (np.array(mask, float) / 255 * fall * strength * 255).astype(np.uint8)
    return Image.fromarray(layer, "RGBA")


def crescent(w, h, cx, cy, r, color=GOLD):
    big = Image.new("L", (w, h), 0)
    ImageDraw.Draw(big).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    cut = Image.new("L", (w, h), 0)
    ox, oy, rr = cx + r * 0.42, cy - r * 0.22, r * 0.86
    ImageDraw.Draw(cut).ellipse((ox - rr, oy - rr, ox + rr, oy + rr), fill=255)
    mask = Image.fromarray(np.clip(np.array(big, int) - np.array(cut, int), 0, 255).astype(np.uint8))
    halo = Image.new("RGBA", (w, h), color + (0,))
    halo.putalpha(mask.filter(ImageFilter.GaussianBlur(r * 0.35)).point(lambda v: int(v * 0.8)))
    moon = Image.new("RGBA", (w, h), color + (0,))
    moon.putalpha(mask)
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(halo)
    out.alpha_composite(moon)
    return out


def sparkle(draw, x, y, r, color, k=0.22):
    q = r * k
    draw.polygon([(x, y - r), (x + q, y - q), (x + r, y), (x + q, y + q), (x, y + r), (x - q, y + q), (x - r, y), (x - q, y - q)], fill=color)


def stars(w, h, seed, count, avoid, rmin, rmax):
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    rnd = random.Random(seed)
    placed = tries = 0
    while placed < count and tries < 4000:
        tries += 1
        x, y = rnd.uniform(0.05, 0.95) * w, rnd.uniform(0.05, 0.95) * h
        if avoid(x / w, y / h):
            continue
        r = rnd.uniform(rmin, rmax)
        c = (255, 244, 214, rnd.randint(180, 255)) if rnd.random() < 0.7 else (255, 255, 255, rnd.randint(160, 235))
        if r > (rmin + rmax) / 2:
            sparkle(d, x, y, r, c)
        else:
            d.ellipse((x - r / 3, y - r / 3, x + r / 3, y + r / 3), fill=c)
        placed += 1
    return layer


def downsample(img, w, h):
    return img.resize((w, h), Image.LANCZOS)


# ─── ÇİZİMLERİ YERLEŞTİRME ───

def place(base, im, cx, top, shadow=True, blur=None, offset=None, opacity=110):
    x, top = int(round(cx - im.width / 2)), int(round(top))
    if shadow:
        blur = blur or max(4, im.height // 30)
        offset = offset or (0, max(3, im.height // 45))
        a = im.split()[3].point(lambda v: v * opacity // 255)
        sh = Image.new("RGBA", im.size, (8, 6, 30, 0))
        sh.putalpha(a)
        pad = blur * 3
        canvas = Image.new("RGBA", (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0))
        canvas.paste(sh, (pad + offset[0], pad + offset[1]), sh)
        base.alpha_composite(canvas.filter(ImageFilter.GaussianBlur(blur)), (x - pad, top - pad))
    base.alpha_composite(im, (x, top))


# ─── SİMGE ───

def icon(N):
    """Gece mavisi gök, hilal ay; ayıcık sihirli masal kitabının arkasında, kitaptan altın ışık yükselir."""
    book_w = int(N * 0.80)
    book = sharp_scaled(BOOK, width=book_w)
    book_top = N * 0.905 - book.height
    src_y = book_top + book.height * 0.30

    W = N * SS
    bg = radial_bg(W, W, W * 0.5, W * 0.45, W * 0.82, SKY_IN, SKY_OUT)
    bg.alpha_composite(crescent(W, W, W * 0.80, W * 0.19, W * 0.10))
    bg.alpha_composite(rays(W, W, W * 0.5, src_y * SS, reach=W * 0.75))
    bg.alpha_composite(glow(W, W, W * 0.5, book_top * SS, W * 0.34, strength=0.7))
    bg.alpha_composite(stars(W, W, 13, 24, rmin=3 * SS * N / 512, rmax=9 * SS * N / 512,
                             avoid=lambda x, y: math.hypot(x - 0.5, y - 0.45) < 0.34 or math.hypot(x - 0.8, y - 0.19) < 0.14))
    base = downsample(bg, N, N)

    bear = sharp_scaled(BEAR, height=int(N * 0.66))
    place(base, bear, N * 0.5, N * 0.075)
    place(base, book, N * 0.5, book_top)
    return base


# ─── TANITIM GÖRSELİ ───

def feature(Wd=1024, Hd=500):
    """Solda logo (arkasında sıcak ışık), sağda kitabın arkasındaki ayıcık; gece mavisi gök, hilal ve yıldızlar."""
    cx = Wd * 0.75
    book = sharp_scaled(BOOK, width=int(Wd * 0.38))
    book_top = Hd * 0.95 - book.height
    bear_h = int(Hd * 0.62)
    if book_top - bear_h * 0.60 < Hd * 0.05:  # kulaklar kenara değmesin
        bear_h = int((book_top - Hd * 0.05) / 0.60)
    bear = sharp_scaled(BEAR, height=bear_h)
    bear_top = book_top - bear.height * 0.60
    logo = sharp_scaled(LOGO, width=int(Wd * 0.46), amount=55)
    moon = (0.915, 0.19, 0.085)  # x, y (oran), yarıçap (yüksekliğe oran)

    W, H = Wd * SS, Hd * SS
    bg = radial_bg(W, H, W * 0.68, H * 0.45, W * 0.78, SKY_IN, SKY_OUT)
    bg.alpha_composite(glow(W, H, W * 0.29, H * 0.50, W * 0.36, color=CREAM, strength=0.95))
    bg.alpha_composite(crescent(W, H, W * moon[0], H * moon[1], H * moon[2]))
    bg.alpha_composite(rays(W, H, cx * SS, (book_top + book.height * 0.3) * SS, reach=W * 0.40, strength=0.5))
    bg.alpha_composite(glow(W, H, cx * SS, (bear_top + bear.height * 0.3) * SS, W * 0.22, strength=0.5))
    bg.alpha_composite(stars(W, H, 21, 30, rmin=3 * SS, rmax=9 * SS,
                             avoid=lambda x, y: x < 0.55 or math.hypot((x - 0.75) * 2.05, y - 0.45) < 0.42
                             or math.hypot((x - moon[0]) * 2.05, y - moon[1]) < 0.16))
    base = downsample(bg, Wd, Hd)

    place(base, bear, cx, bear_top)
    place(base, book, cx, book_top)
    place(base, logo, Wd * 0.29, Hd * 0.5 - logo.height / 2, shadow=False)
    return base


# ─── TELEFONDAKİ UYGULAMA SİMGESİ (Android uyarlanabilir simge) ───
# Android 8+ simgeyi iki katman ister (108dp) ve telefona göre daire, yuvarlak kare vb. biçimde kırpar.
# Görünen alan ortadaki 72dp'dir (%66,7); her biçimde görünmesi garanti olan alan 66dp çaplı dairedir
# (%61). Ayıcık ve kitap bu dairenin içine sığacak kadar küçültülür; hilal de daire içinde kalır.
# (flutter_launcher_icons 0.13.1 ön katmana kenar boşluğu eklemez; boşluk burada verilir.)
GROUP_SCALE = 0.56


def launcher_layers(N=1024):
    s = GROUP_SCALE
    ty = lambda y: N * (0.5 + (y - 0.49) * s)  # simgedeki konum → katmandaki konum (grup ortada)

    book = sharp_scaled(BOOK, width=int(N * 0.80 * s))
    book_top = ty(0.905) - book.height
    bear = sharp_scaled(BEAR, height=int(N * 0.66 * s))
    moon = (0.685, 0.315, 0.042)

    W = N * SS
    bg = radial_bg(W, W, W * 0.5, W * 0.47, W * 0.60, SKY_IN, SKY_OUT)
    bg.alpha_composite(crescent(W, W, W * moon[0], W * moon[1], W * moon[2]))
    bg.alpha_composite(rays(W, W, W * 0.5, (book_top + book.height * 0.30) * SS, reach=W * 0.48))
    bg.alpha_composite(glow(W, W, W * 0.5, book_top * SS, W * 0.22, strength=0.7))
    bg.alpha_composite(stars(W, W, 31, 22, rmin=3 * SS * N / 512 * 0.8, rmax=9 * SS * N / 512 * 0.8,
                             avoid=lambda x, y: math.hypot(x - 0.5, y - 0.48) < 0.2 or math.hypot(x - moon[0], y - moon[1]) < 0.07
                             or math.hypot(x - 0.5, y - 0.5) > 0.36))
    background = downsample(bg, N, N)

    foreground = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    place(foreground, bear, N * 0.5, ty(0.075))
    place(foreground, book, N * 0.5, book_top)
    return background, foreground


icon(512).save(f"{OUT}/simge-512.png", optimize=True)          # Play: 512x512, 32 bit PNG
icon(1024).save(f"{OUT}/simge-1024.png", optimize=True)
feature().convert("RGB").save(f"{OUT}/tanitim-1024x500.png", optimize=True)  # Play: 1024x500, saydamlıksız

if len(sys.argv) > 3:  # uygulama simgesi kaynakları (pubspec.yaml → flutter_icons)
    LAUNCH = sys.argv[3]
    background, foreground = launcher_layers(1024)
    background.convert("RGB").save(f"{LAUNCH}/adaptive_background.png", optimize=True)
    foreground.save(f"{LAUNCH}/adaptive_foreground.png", optimize=True)
    # Eski Android sürümleri ve iOS: Play simgesinin kendisi (iOS saydamlık kabul etmez).
    icon(1024).convert("RGB").save(f"{LAUNCH}/icon_full.png", optimize=True)
print("ok")
