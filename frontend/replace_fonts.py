import os
import glob
import re

files = glob.glob('lib/presentation/screens/*selection_screen.dart')
for f in files:
    if 'theme_selection_screen.dart' in f:
        continue
    with open(f, 'r', encoding='utf-8') as file:
        content = file.read()

    # 1. 'Kendi ... Yarat' button font
    content = re.sub(
        r'style:\s*GoogleFonts\.ebGaramond\(\s*fontSize:\s*18,\s*fontWeight:\s*FontWeight\.w900,',
        r'style: GoogleFonts.berkshireSwash(\n                                    fontSize: 18, \n                                    fontWeight: FontWeight.w600,',
        content
    )
    
    # 2. 'Masal Dünyam' title font
    content = re.sub(
        r'style:\s*GoogleFonts\.macondo\(\s*color:\s*const Color\(0xFF5D3A1A\),\s*fontSize:\s*18,.*?fontWeight:\s*FontWeight\.bold,',
        r'style: GoogleFonts.berkshireSwash(\n                                color: const Color(0xFF5D3A1A), \n                                fontSize: 15, \n                                fontWeight: FontWeight.w600,',
        content,
        flags=re.DOTALL
    )

    # 3. Title position
    content = re.sub(
        r'top:\s*h\s*\*\s*0\.16,.*?left:\s*0,\s*right:\s*0,',
        r'top: h * 0.155,\n                            left: 4,\n                            right: 0,',
        content,
        flags=re.DOTALL
    )

    # 4. TextField block
    old_tf = r'''                          Positioned(
                            top: h * 0\.44, 
                            left: w * 0\.28, 
                            right: w * 0\.28,
                            height: h * 0\.15,
                            child: Center(
                              child: TextField(
                                textAlign: TextAlign\.center,
                                decoration: const InputDecoration(
                                  filled: true,
                                  fillColor: Colors\.transparent, // Arka plan resmin kendi sarı kutusu
                                  border: InputBorder\.none,
                                  contentPadding: EdgeInsets\.zero,
                                ),
                                style: GoogleFonts\.nunito(
                                  color: const Color\(0xFF4A2B0F\),
                                  fontWeight: FontWeight\.bold,
                                  fontSize: 16, 
                                ),
                              ),
                            ),
                          ),'''
    
    new_tf = r'''                          Positioned(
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
                          ),'''
    
    content = content.replace(old_tf, new_tf)

    # 5. Vazgeç / Ekle font
    content = re.sub(
        r'style:\s*GoogleFonts\.macondo\(\s*color:\s*const Color\(0xFFFFE492\),\s*fontSize:\s*15.*?,\s*fontWeight:\s*FontWeight\.bold,',
        r'style: GoogleFonts.berkshireSwash(\n                                    color: const Color(0xFFFFE492),\n                                    fontSize: 16,\n                                    fontWeight: FontWeight.w600,',
        content,
        flags=re.DOTALL
    )

    with open(f, 'w', encoding='utf-8') as file:
        file.write(content)
