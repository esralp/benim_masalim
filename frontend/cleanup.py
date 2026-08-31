import os
import re
import glob

base_dir = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib'
screens_dir = os.path.join(base_dir, 'presentation', 'screens')

# Fix loading_animation_screen.dart
loading_path = os.path.join(screens_dir, 'loading_animation_screen.dart')
with open(loading_path, 'r', encoding='utf-8') as f:
    loading_content = f.read()

loading_content = loading_content.replace(
    "StoryRequest.start(active?.name ?? widget.name ?? '')",
    "StoryRequest(name: active?.name ?? widget.name ?? '', age: active?.age ?? widget.age ?? 0, gender: active?.gender ?? widget.gender ?? '')"
)
with open(loading_path, 'w', encoding='utf-8') as f:
    f.write(loading_content)


# Fix all selection screens
selection_screens = glob.glob(os.path.join(screens_dir, '*_selection_screen.dart'))
for screen_path in selection_screens:
    with open(screen_path, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Fix the double comma )),, -> )),
    content = content.replace(')),,', ')),')
    
    # Fix widget.name -> widget.request.name in UI text
    content = content.replace('${widget.name}', '${widget.request.name}')
    
    with open(screen_path, 'w', encoding='utf-8') as f:
        f.write(content)

print("Cleanup done!")
