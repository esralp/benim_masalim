import glob
import re

files = glob.glob(r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens\*.dart')

for filepath in files:
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
        
    original_content = content
    needs_save = False

    # Check if there is an InputDecoration
    if 'InputDecoration(' in content:
        # Check if we already have counterText
        if "counterText: ''" not in content and 'counterText: ""' not in content:
            
            # Simple replace for const InputDecoration(
            if 'const InputDecoration(' in content:
                content = content.replace('const InputDecoration(', "const InputDecoration(\n                                    counterText: '',")
                needs_save = True
                
            # Simple replace for non-const InputDecoration( (like in splash screen)
            elif 'InputDecoration(' in content:
                # We need to make sure we don't accidentally replace other ones, but usually it's safe if it's related to the TextField
                # Let's replace the one inside splash_screen
                content = content.replace('InputDecoration(\n', "InputDecoration(\n                                    counterText: '',\n")
                needs_save = True

    if needs_save and content != original_content:
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f"Updated {filepath}")
