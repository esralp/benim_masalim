import glob
import re

files = glob.glob('lib/presentation/screens/*selection_screen.dart')
for f in files:
    with open(f, 'r', encoding='utf-8') as file:
        content = file.read()

    # Shift the button horizontally by -10 pixels (Left) to center it optically
    content = re.sub(
        r'offset:\s*const\s*Offset\(0,\s*-60\),',
        r'offset: const Offset(-10, -60), // Asimetriyi çözmek için sola çekildi',
        content
    )

    with open(f, 'w', encoding='utf-8') as file:
        file.write(content)

print("Done shifting button left.")
