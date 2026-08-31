import glob
import re

files = glob.glob('lib/presentation/screens/*selection_screen.dart')
for f in files:
    with open(f, 'r', encoding='utf-8') as file:
        content = file.read()

    # Revert back to original offset(0, -60) because the bug was in splash_screen all along!
    content = re.sub(
        r'offset:\s*const\s*Offset\(30,\s*-60\).*?',
        r'offset: const Offset(0, -60), // Butonu kitaplığa doğru yukarı kaydırdık',
        content
    )

    with open(f, 'w', encoding='utf-8') as file:
        file.write(content)

print("Done reverting selection screens.")
