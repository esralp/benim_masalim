import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for filepath in files:
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Animasyon süresini 1200'den 1800'e çıkaralım (1.8 saniye)
    content = content.replace("Duration(milliseconds: 1200)", "Duration(milliseconds: 1800)")

    # Navigator.push etrafına Future.delayed(1000ms) ekleyelim
    # Sadece bir kere eklediğimizden emin olmak için kontrol edelim
    if "Future.delayed(const Duration(milliseconds: 1000)" not in content:
        pattern = re.compile(r'(Navigator\.push\((?:[^;]|\n)*?\);)')
        
        def repl(match):
            # Bulunan Navigator.push bloğunu Future.delayed ile sar
            return "Future.delayed(const Duration(milliseconds: 1000), () {\n" + match.group(1) + "\n});"
            
        content = pattern.sub(repl, content)

    with open(filepath, 'w', encoding='utf-8') as f:
        f.write(content)
        
print("Done!")
