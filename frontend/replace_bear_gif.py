import os
import glob
import re

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for file_path in files:
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    # We want to replace the ternary operator that switches between static_bear.png and animated_bear.gif
    # with just 'assets/images/ayicik_karistiriyor.gif'
    
    # Regex to find something like:
    # _droppedTheme == null ? 'assets/images/static_bear.png' : 'assets/images/animated_bear.gif',
    # We can just match the two strings since it spans multiple lines.
    
    pattern = r"_[a-zA-Z]+ == null\s*\n\s*\?\s*'assets/images/static_bear\.png'\s*\n\s*:\s*'assets/images/animated_bear\.gif'"
    replacement = "'assets/images/ayicik_karistiriyor.gif'"
    
    new_content, count = re.subn(pattern, replacement, content)
    
    if count > 0:
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(new_content)
        print(f"Updated: {os.path.basename(file_path)}")
    else:
        # Fallback if the pattern doesn't match exactly
        print(f"Skipped (target not found): {os.path.basename(file_path)}")

print("Done!")
