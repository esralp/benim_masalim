import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for filepath in files:
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # 1. Navigator.push öncesine Future.delayed koyma
    # Normalde kod şöyle:
    # Navigator.push(
    #   context,
    
    # Buna Future.delayed ekleyelim
    # "Navigator.push(" i bulduğumuzda eğer etrafında Future.delayed yoksa ekleyelim.
    # Bu basit bir string replace ile yapılabilir ama çok dikkatli olmalıyız.
    
    # Tüm dosyalardaki Navigator.push( çağrılarını şu şekilde sarmalayalım:
    # Future.delayed(const Duration(milliseconds: 800), () {
    #   Navigator.push(
    #     ...
    #   );
    # });
    
    # Ancak navigator'un bitişini bulmak zordur.
    # Bunun yerine sadece 'Navigator.push(' satırını değiştirelim:
    content = content.replace("Navigator.push(", "Future.delayed(const Duration(milliseconds: 800), () { Navigator.push(")
    
    # Ve geçiş animasyonlarının süresini artıralım:
    content = content.replace("transitionDuration: const Duration(milliseconds: 1200),", "transitionDuration: const Duration(milliseconds: 1800),")
    
    # NOT: Future.delayed'in kapanış süslü parantezini } nerede kapatacağız?
    # Navigator.push(..., PageRouteBuilder(...));
    # Bu satırın sonundaki noktalı virgülü bulup altına }); eklememiz lazım.
    # Regex kullanalım:
    content = re.sub(r'(Navigator\.push\([\s\S]*?;\s*})', r'\1', content) # Bu çalışmaz, iptal.

    pass
