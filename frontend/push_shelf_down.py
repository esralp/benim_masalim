import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for file_path in files:
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    # Change 'const SizedBox(height: 40),' to 'const SizedBox(height: 70),'
    # This pushes the entire shelf (with the bear and button) down so the bear's head doesn't touch the top banner.
    
    pattern = r"const SizedBox\(height:\s*40\),"
    replacement = r"const SizedBox(height: 70),"
    
    new_content, count = re.subn(pattern, replacement, content)
    
    if count > 0:
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(new_content)
        print(f"Updated: {os.path.basename(file_path)} (count: {count})")
    else:
        print(f"Skipped (target not found): {os.path.basename(file_path)}")

print("Done!")
