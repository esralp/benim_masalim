"""Senin Masalın / Pofi: sosyal medya görselleri (YouTube kanal bannerı ve profil resmi).

Mağaza görselleriyle aynı parçaları kullanır (make_store_graphics.py): gece mavisi gök, hilal, yıldızlar,
logo, ayıcık (Pofi) ve masal kitabı. Yardımcı fonksiyonlar o dosyadan alınır; o dosya çalışırken
üç mağaza görselini de yazar, bu yüzden çıktıları geçici bir klasöre yazdırılır.

YouTube banner ölçüleri: 2560x1440 (en az 2048x1152, en çok 6 MB). Her cihazda görünen güvenli alan
ortadaki 1235x338 pikseldir; logo ve Pofi bu alana sığar. Telefonda ortadaki ~1546x423, masaüstünde
2560x423 şerit görünür; TV'de görselin tamamı.

Kullanım: python make_social_graphics.py <frontend klasörü> <çıktı klasörü>
Çıktılar: youtube-banner-2560x1440.png, profil-800.png
"""
import math
import os
import runpy
import sys
import tempfile

from PIL import Image

FRONT, OUT = sys.argv[1], sys.argv[2]
HERE = os.path.dirname(os.path.abspath(__file__))
os.makedirs(OUT, exist_ok=True)

# make_store_graphics.py'yi geçici bir klasöre çalıştırıp yardımcılarını al
_argv = sys.argv
with tempfile.TemporaryDirectory() as tmp:
    sys.argv = [_argv[0], FRONT, tmp]
    g = runpy.run_path(os.path.join(HERE, "make_store_graphics.py"))
    sys.argv = _argv

radial_bg, glow, rays, crescent, stars = g["radial_bg"], g["glow"], g["rays"], g["crescent"], g["stars"]
sharp_scaled, place = g["sharp_scaled"], g["place"]
BEAR, BOOK, LOGO = g["BEAR"], g["BOOK"], g["LOGO"]
SKY_IN, SKY_OUT, CREAM = g["SKY_IN"], g["SKY_OUT"], g["CREAM"]


def banner(W=2560, H=1440):
    cx, cy = W / 2, H / 2
    # Güvenli alan: x 662-1897, y 551-889. Logo solda, Pofi (kitapla) sağda.
    logo = sharp_scaled(LOGO, width=730, amount=55)
    book = sharp_scaled(BOOK, width=300)
    book_top = 889 - book.height
    bear_h = int((book_top - 560) / 0.60)          # kulaklar güvenli alanın üstüne taşmasın
    bear = sharp_scaled(BEAR, height=bear_h)
    bear_top = book_top - bear.height * 0.60
    logo_cx, logo_top = 662 + logo.width / 2, cy - logo.height / 2
    group_cx = 1897 - book.width / 2

    bg = radial_bg(W, H, cx, cy, W * 0.62, SKY_IN, SKY_OUT)
    bg.alpha_composite(glow(W, H, logo_cx, cy, 700, color=CREAM, strength=0.9))
    bg.alpha_composite(rays(W, H, group_cx, book_top + book.height * 0.3, reach=900, strength=0.5))
    bg.alpha_composite(glow(W, H, group_cx, bear_top + bear.height * 0.3, 380, strength=0.5))

    # Hilal ve yıldızlar 2 kat büyük çizilip küçültülür (pürüzsüz kenar); logonun ve Pofi'nin bölgesi boş
    S = 2
    def avoid(x, y):
        return 0.245 <= x <= 0.76 and 0.34 <= y <= 0.68
    layer = stars(W * S, H * S, 77, 70, avoid, rmin=6 * S, rmax=17 * S).resize((W, H), Image.LANCZOS)
    bg.alpha_composite(layer)
    mx, my, mr = int(W * 0.865), int(H * 0.40), 78
    pad = mr * 3
    moon = crescent(pad * 2 * S, pad * 2 * S, pad * S, pad * S, mr * S).resize((pad * 2, pad * 2), Image.LANCZOS)
    bg.alpha_composite(moon, (mx - pad, my - pad))

    place(bg, bear, group_cx, bear_top)
    place(bg, book, group_cx, book_top)
    place(bg, logo, logo_cx, logo_top, shadow=False)
    return bg.convert("RGB")


def profile(N=800):
    """Yuvarlak kırpmaya uygun: Pofi ve kitap dairenin içinde kalır (uyarlanabilir simgenin katmanlarından)."""
    g["launcher_layers"].__globals__["GROUP_SCALE"] = 0.78
    background, foreground = g["launcher_layers"](N)
    out = background.convert("RGBA")
    out.alpha_composite(foreground)
    return out.convert("RGB")


banner().save(os.path.join(OUT, "youtube-banner-2560x1440.png"), optimize=True)
profile().save(os.path.join(OUT, "profil-800.png"), optimize=True)
print("ok")
