import os
import re
import glob

base_dir = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens'
selection_screens = glob.glob(os.path.join(base_dir, '*_selection_screen.dart'))

for screen_path in selection_screens:
    with open(screen_path, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # We want to replace any dictionary in _themes that has 'name' but no 'image'
    # Wait, the simplest regex is to just replace 'name': '...' with 'image': 'assets/images/magical_forest.jpg', 'name': '...'
    # Or just replace {'emoji' with {'image': 'assets/images/magical_forest.jpg', 'emoji'
    
    # Since I just generated all those lists with {'emoji': ..., we can just replace that string!
    new_content = content.replace("{'emoji':", "{'image': 'assets/images/magical_forest.jpg', 'emoji':")
    
    # Also in theme_selection_screen.dart some might not have images, let's fix them too
    new_content = new_content.replace("{'emoji':", "{'image': 'assets/images/magical_forest.jpg', 'emoji':")
    
    # And we also need to fix the Text rendering if there's any bug, but providing 'image' will bypass the if(containsKey('image')) check!
    
    if new_content != content:
        with open(screen_path, 'w', encoding='utf-8') as f:
            f.write(new_content)
        print(f"Added dummy image to: {os.path.basename(screen_path)}")

print("Done!")
