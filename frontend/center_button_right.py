import glob
import re

files = glob.glob('lib/presentation/screens/*selection_screen.dart')
for f in files:
    with open(f, 'r', encoding='utf-8') as file:
        content = file.read()

    # Shift the button horizontally by +10 pixels (Right) to center it optically
    content = re.sub(
        r'offset:\s*const\s*Offset\(-10,\s*-60\),\s*//\s*Asimetriyi\s*çözmek\s*için\s*sola\s*çekildi',
        r'offset: const Offset(10, -60), // Butonu sağa çekerek optik olarak ortaladık',
        content
    )

    with open(f, 'w', encoding='utf-8') as file:
        file.write(content)

print("Done shifting button right.")
