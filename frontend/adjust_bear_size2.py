import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for file_path in files:
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    # 1. Change width: 260 to width: 380
    pattern1 = r"width:\s*260,?"
    replacement1 = r"width: 380,"
    new_content, count1 = re.subn(pattern1, replacement1, content)
    
    # 2. Change top: -20 to top: -45
    pattern2 = r"(Positioned\(\s*top:\s*)-20(,?)"
    replacement2 = r"\g<1>-45\g<2>"
    new_content, count2 = re.subn(pattern2, replacement2, new_content)
    
    if count1 > 0 or count2 > 0:
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(new_content)
        print(f"Updated: {os.path.basename(file_path)} (width: {count1}, top: {count2})")
    else:
        print(f"Skipped (target not found): {os.path.basename(file_path)}")

print("Done!")
