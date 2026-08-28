import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for file_path in files:
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    # Change top: -45 to top: -65 to move the bear UP relative to the shelf
    pattern = r"(Positioned\(\s*top:\s*)-45(,?)"
    replacement = r"\g<1>-65\g<2>"
    
    new_content, count = re.subn(pattern, replacement, content)
    
    if count > 0:
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(new_content)
        print(f"Updated: {os.path.basename(file_path)} (count: {count})")
    else:
        print(f"Skipped (target not found): {os.path.basename(file_path)}")

print("Done!")
