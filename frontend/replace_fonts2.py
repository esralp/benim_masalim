import os
import glob
import re

files = glob.glob('lib/presentation/screens/*selection_screen.dart')
for f in files:
    if 'theme_selection_screen.dart' in f:
        continue
    with open(f, 'r', encoding='utf-8') as file:
        content = file.read()

    # 1. Kendi ... Yarat button font
    content = re.sub(
        r'style:\s*GoogleFonts\.ebGaramond\([^)]+\)',
        r'style: GoogleFonts.berkshireSwash(\n                                    fontSize: 18, \n                                    fontWeight: FontWeight.w600,\n                                    color: const Color(0xFF4A2B0F),\n                                  )',
        content
    )
    
    # 2. Masal Dünyam title font
    content = re.sub(
        r'style:\s*GoogleFonts\.macondo\(\s*color:\s*const Color\(0xFF5D3A1A\),\s*fontSize:\s*18,\s*//.*?\s*fontWeight:\s*FontWeight\.bold,\s*\)',
        r'style: GoogleFonts.berkshireSwash(\n                                color: const Color(0xFF5D3A1A), \n                                fontSize: 15, \n                                fontWeight: FontWeight.w600,\n                              )',
        content,
        flags=re.DOTALL
    )

    # 3. TextField block
    content = re.sub(
        r'Positioned\(\s*top:\s*h\s*\*\s*0\.44,\s*left:\s*w\s*\*\s*0\.28,\s*right:\s*w\s*\*\s*0\.28,\s*height:\s*h\s*\*\s*0\.15,\s*child:\s*Center\(\s*child:\s*TextField\(\s*textAlign:\s*TextAlign\.center,\s*decoration:\s*const\s*InputDecoration\(\s*filled:\s*true,\s*fillColor:\s*Colors\.transparent,.*?border:\s*InputBorder\.none,\s*contentPadding:\s*EdgeInsets\.zero,\s*\),\s*style:\s*GoogleFonts\.nunito\(\s*color:\s*const\s*Color\(0xFF4A2B0F\),\s*fontWeight:\s*FontWeight\.bold,\s*fontSize:\s*16,\s*\),\s*\),\s*\),\s*\)',
        r'''Positioned(
                            top: h * 0.44, 
                            left: w * 0.36, 
                            right: w * 0.28, 
                            height: h * 0.15,
                            child: Transform.translate(
                              offset: const Offset(0, -8),
                              child: Center(
                                child: TextField(
                                  textAlign: TextAlign.center,
                                  decoration: const InputDecoration(
                                    filled: true,
                                    fillColor: Colors.transparent, 
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  style: GoogleFonts.berkshireSwash(
                                    color: const Color(0xFF4A2B0F),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 18, 
                                  ),
                                ),
                              ),
                            ),
                          )''',
        content,
        flags=re.DOTALL
    )

    # 4. Vazgeç and Ekle button font
    content = re.sub(
        r'style:\s*GoogleFonts\.macondo\(\s*color:\s*const\s*Color\(0xFFFFE492\),\s*fontSize:\s*15(?:,\s*//.*?)?,\s*fontWeight:\s*FontWeight\.bold,\s*\)',
        r'style: GoogleFonts.berkshireSwash(\n                                    color: const Color(0xFFFFE492),\n                                    fontSize: 16,\n                                    fontWeight: FontWeight.w600,\n                                  )',
        content,
        flags=re.DOTALL
    )

    with open(f, 'w', encoding='utf-8') as file:
        file.write(content)

print("Done replacing.")
