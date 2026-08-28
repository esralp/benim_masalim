import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for file_path in files:
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    # We want to change Curves.easeInOutCubic to Curves.easeInOut
    # and transitionDuration: const Duration(milliseconds: 800) to 500
    
    content = content.replace('var curve = Curves.easeInOutCubic;', 'var curve = Curves.easeInOut;')
    content = content.replace('transitionDuration: const Duration(milliseconds: 800)', 'transitionDuration: const Duration(milliseconds: 500)')
    content = content.replace('transitionDuration: const Duration(milliseconds: 600)', 'transitionDuration: const Duration(milliseconds: 500)')
    
    with open(file_path, "w", encoding="utf-8") as f:
        f.write(content)
    print(f"Updated: {os.path.basename(file_path)}")

print("Done!")
