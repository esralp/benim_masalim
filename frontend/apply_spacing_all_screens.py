import os
import glob

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

target_str = """                // Banner ile raf arası boşluk Stack içine alındı (Hit Test sorunu çözümü)
                const SizedBox(height: 0),"""

replacement_str = """                // Banner ile raf arasına boşluk ekleyerek ayıcık ve kitaplığı aşağı ittik
                const SizedBox(height: 40),"""

for file_path in files:
    if "theme_selection_screen.dart" in file_path:
        continue
    
    with open(file_path, "r", encoding="utf-8") as f:
        content = f.read()
    
    if target_str in content:
        new_content = content.replace(target_str, replacement_str)
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(new_content)
        print(f"Updated: {os.path.basename(file_path)}")
    else:
        print(f"Skipped (target not found): {os.path.basename(file_path)}")

print("Done!")
