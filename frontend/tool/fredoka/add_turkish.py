"""Fredoka'ya eksik Türkçe harfleri (ş Ş ğ Ğ İ) bileşik glif olarak ekler.

Konumlar yazı tipinin kendi verisinden hesaplanır:
- üst işaretler (breve, nokta): GPOS mark-to-base çapaları (tasarımcının ö, û gibi harflerde kullandığıyla aynı);
- çengel (cedilla): yazı tipindeki ç / Ç bileşiklerinden çıkarılan çengel çapası.
İ'nin noktası, Ö'deki iki noktayla aynı yüksekliğe hizalanır.
"""
import sys
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import Glyph, GlyphComponent

src, dst = sys.argv[1], sys.argv[2]
f = TTFont(src)
glyf, hmtx = f["glyf"], f["hmtx"]

def bbox(name):
    g = glyf[name]
    g.recalcBounds(glyf)
    return g.xMin, g.yMin, g.xMax, g.yMax

def comp_offset(composite, component):
    for c in glyf[composite].components:
        if c.glyphName == component:
            return c.x, c.y
    raise KeyError((composite, component))

# GPOS çapaları: taban glif -> {sınıf: (x, y)}, işaret -> (sınıf, (x, y))
base_anchors, mark_anchors = {}, {}
for lookup in f["GPOS"].table.LookupList.Lookup:
    for st in lookup.SubTable:
        t = st.ExtSubTable if lookup.LookupType == 9 else st
        if type(t).__name__ != "MarkBasePos":
            continue
        for i, m in enumerate(t.MarkCoverage.glyphs):
            r = t.MarkArray.MarkRecord[i]
            mark_anchors.setdefault(m, (r.Class, (r.MarkAnchor.XCoordinate, r.MarkAnchor.YCoordinate)))
        for i, b in enumerate(t.BaseCoverage.glyphs):
            for ci, a in enumerate(t.BaseArray.BaseRecord[i].BaseAnchor):
                if a is not None:
                    base_anchors.setdefault(b, {}).setdefault(ci, (a.XCoordinate, a.YCoordinate))

def top_offset(base, mark):
    cls, (mx, my) = mark_anchors[mark]
    bx, by = base_anchors[base][cls]
    return bx - mx, by - my

# Çengelin çapası, ç (c + uni0327) ve Ç (C + uni0327) bileşiklerinden; alt çapa sınıfı c/C'de 1.
BOTTOM = 1
def cedilla_offset(base, ref_base, ref_composite):
    rx, ry = base_anchors[ref_base][BOTTOM]
    ox, oy = comp_offset(ref_composite, "uni0327")
    anchor = (rx - ox, ry - oy)                     # çengelin kendi çapası
    bx, by = base_anchors[base][BOTTOM]
    return bx - anchor[0], by - anchor[1]

dx_i, _ = top_offset("I", "uni0307")
_, o_dy = comp_offset("Odieresis", "uni0308")
dot_dy = (bbox("uni0308")[1] + o_dy) - bbox("uni0307")[1]  # noktayı Ö'nün iki noktasıyla aynı yükseğe hizala

new = {
    "scedilla": (0x015F, "s", "uni0327", cedilla_offset("s", "c", "ccedilla")),
    "Scedilla": (0x015E, "S", "uni0327", cedilla_offset("S", "C", "Ccedilla")),
    "gbreve": (0x011F, "g", "uni0306", top_offset("g", "uni0306")),
    "Gbreve": (0x011E, "G", "uni0306", top_offset("G", "uni0306")),
    "Idotaccent": (0x0130, "I", "uni0307", (dx_i, dot_dy)),
}

order = f.getGlyphOrder()
for name, (cp, base, mark, (dx, dy)) in new.items():
    assert name not in glyf, name
    g = Glyph()
    g.numberOfContours = -1
    g.components = []
    for gname, x, y in [(base, 0, 0), (mark, round(dx), round(dy))]:
        c = GlyphComponent()
        c.glyphName, c.x, c.y, c.flags = gname, x, y, 0
        g.components.append(c)
    g.components[0].flags = 0x0200  # USE_MY_METRICS: ilerleme genişliği taban harften
    glyf[name] = g  # glyf tablosu glifi glyph order'a kendisi ekler
    hmtx[name] = hmtx[base]
    for table in f["cmap"].tables:
        if table.isUnicode():
            table.cmap[cp] = name
    print(f"{name} U+{cp:04X} = {base} + {mark} @ ({round(dx)}, {round(dy)})")

f.setGlyphOrder(list(glyf.glyphOrder))
if f["post"].formatType == 2.0:
    f["post"].extraNames = []
    f["post"].mapping = {}

# Kerning: yeni harfler taban harfin sınıflarına eklenir (ör. "ş" ile "s" aynı aralıkla dizilir).
for lookup in f["GPOS"].table.LookupList.Lookup:
    for st in lookup.SubTable:
        t = st.ExtSubTable if lookup.LookupType == 9 else st
        if type(t).__name__ != "PairPos" or t.Format != 2:
            continue
        for name, (_, base, _, _) in new.items():
            if base in t.Coverage.glyphs and name not in t.Coverage.glyphs:
                t.Coverage.glyphs.append(name)
            if base in t.ClassDef1.classDefs:
                t.ClassDef1.classDefs[name] = t.ClassDef1.classDefs[base]
            if base in t.ClassDef2.classDefs:
                t.ClassDef2.classDefs[name] = t.ClassDef2.classDefs[base]

# Sürüm adına not düş (OFL: değiştirilmiş sürüm olduğu belli olsun).
for rec in f["name"].names:
    if rec.nameID == 5:
        rec.string = rec.toUnicode() + "; Turkish letters added (Benim Masalim)"
f.save(dst)

check = TTFont(dst).getBestCmap()
missing = [hex(c) for c in [0x15F, 0x15E, 0x11F, 0x11E, 0x130, 0x131, 0xE7, 0xC7, 0xF6, 0xD6, 0xFC, 0xDC] if c not in check]
print("eksik:", missing or "yok")
