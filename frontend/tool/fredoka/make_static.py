import sys
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

src, outdir = sys.argv[1], sys.argv[2]
probe = [0x15F, 0x15E, 0x11F, 0x11E, 0x130, 0x131, 0xE7, 0xC7, 0xF6, 0xD6, 0xFC, 0xDC, 0xE2, 0xEE, 0xFB]
for weight, name in [(600, "SemiBold"), (700, "Bold")]:
    font = TTFont(src)
    axes = {a.axisTag: (a.minValue, a.defaultValue, a.maxValue) for a in font["fvar"].axes}
    loc = {"wght": weight}
    if "wdth" in axes:
        loc["wdth"] = 100
    inst = instancer.instantiateVariableFont(font, loc, updateFontNames=True)
    cmap = inst.getBestCmap()
    missing = [hex(c) for c in probe if c not in cmap]
    out = f"{outdir}/Fredoka-{name}.ttf"
    inst.save(out)
    print(name, "axes", axes, "eksik", missing, "glif", len(inst.getGlyphOrder()), "->", out)
