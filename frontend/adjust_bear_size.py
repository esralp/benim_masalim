import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for file_path in files:
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    # 1. Change width: 950 to width: 260
    pattern1 = r"width:\s*950,?"
    replacement1 = r"width: 260,"
    new_content, count1 = re.subn(pattern1, replacement1, content)
    
    # 2. Change top: -75 to top: -20 (since shrinking the image will pull its feet up, we need to move it down)
    pattern2 = r"(Positioned\(\s*top:\s*)-75(,?)"
    replacement2 = r"\g<1>-20\g<2>"
    new_content, count2 = re.subn(pattern2, replacement2, new_content)
    
    if count1 > 0 or count2 > 0:
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(new_content)
        print(f"Updated: {os.path.basename(file_path)} (width: {count1}, top: {count2})")
    else:
        print(f"Skipped (target not found): {os.path.basename(file_path)}")

print("Done!")
