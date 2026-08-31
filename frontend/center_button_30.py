import glob
import re

files = glob.glob('lib/presentation/screens/*selection_screen.dart')
for f in files:
    with open(f, 'r', encoding='utf-8') as file:
        content = file.read()

    # Shift the button horizontally by +30 pixels (Right) to counteract the transparent padding inside the PNG
    content = re.sub(
        r'offset:\s*const\s*Offset\(10,\s*-60\).*?',
        r'offset: const Offset(30, -60), // Resmin içindeki şeffaf boşluktan dolayı 30 piksel sağa çekildi',
        content
    )

    with open(f, 'w', encoding='utf-8') as file:
        file.write(content)

print("Done shifting button 30px right.")
