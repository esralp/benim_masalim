import glob
import re

files = glob.glob(r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens\*.dart')

for filepath in files:
    if 'splash_screen.dart' in filepath:
        continue # Already handled

    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()

    # Find and replace all GoogleFonts.<anything> to GoogleFonts.berkshireSwash
    # Examples: GoogleFonts.ebGaramond, GoogleFonts.cinzel, GoogleFonts.rubik
    # Except if it's already berkshireSwash
    content = re.sub(r'GoogleFonts\.(?!berkshireSwash)[a-zA-Z]+\(', r'GoogleFonts.berkshireSwash(', content)

    with open(filepath, 'w', encoding='utf-8') as f:
        f.write(content)

print("Updated all other screens to use Berkshire Swash font!")
