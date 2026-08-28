import os
import glob

screens_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens"
widgets_dir = r"C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\widgets"

# Fix ParchmentBanner
banner_path = os.path.join(widgets_dir, "parchment_banner.dart")
with open(banner_path, 'r', encoding='utf-8') as f:
    banner_content = f.read()

banner_content = banner_content.replace('w * 0.85', 'w * 0.75')
banner_content = banner_content.replace('fontSize: 24,', 'fontSize: 22,')
banner_content = banner_content.replace('fontSize: 14,', 'fontSize: 13,')

with open(banner_path, 'w', encoding='utf-8') as f:
    f.write(banner_content)
print("Updated ParchmentBanner")

# Fix Back Navigation and Top Margin in Screens
screen_files = glob.glob(os.path.join(screens_dir, "*_selection_screen.dart"))

for file in screen_files:
    with open(file, 'r', encoding='utf-8') as f:
        content = f.read()

    # Move banner up
    content = content.replace('const SizedBox(height: 25),', 'const SizedBox(height: 10),')
    content = content.replace('const SizedBox(height: 30),', 'const SizedBox(height: 10),')
    content = content.replace('const SizedBox(height: 20),', 'const SizedBox(height: 10),')
    
    # Back Navigation Fix
    search_str = """                                  transitionDuration: const Duration(milliseconds: 800),
                                ),
                              );"""
    
    replace_str = """                                  transitionDuration: const Duration(milliseconds: 800),
                                ),
                              ).then((_) {
                                if (mounted) {
                                  setState(() {
                                    _droppedTheme = null;
                                  });
                                }
                              });"""
                              
    if search_str in content:
        content = content.replace(search_str, replace_str)
        print(f"Fixed back navigation in {os.path.basename(file)}")
    else:
        # fallback to regex if spacing differs
        import re
        regex = re.compile(r"transitionDuration:\s*const\s*Duration\(milliseconds:\s*800\),\s*\),\s*\);")
        if regex.search(content):
            content = regex.sub("""transitionDuration: const Duration(milliseconds: 800),
                                ),
                              ).then((_) {
                                if (mounted) {
                                  setState(() {
                                    _droppedTheme = null;
                                  });
                                }
                              });""", content)
            print(f"Fixed back navigation (regex) in {os.path.basename(file)}")
        else:
            print(f"Warning: pattern not found in {os.path.basename(file)}")

    with open(file, 'w', encoding='utf-8') as f:
        f.write(content)

print("All done!")
