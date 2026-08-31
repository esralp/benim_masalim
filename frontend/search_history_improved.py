import os

history_dirs = [
    r'C:\Users\esgng\AppData\Roaming\Code\User\History',
    r'C:\Users\esgng\AppData\Local\Google',
    r'C:\Users\esgng\.AndroidStudio'
]
output_path = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\history_dump.txt'

found_snippets = []

for hdir in history_dirs:
    if os.path.exists(hdir):
        for root, dirs, files in os.walk(hdir):
            for file in files:
                if file.endswith('.json') or file.endswith('.xml'): 
                    continue
                file_path = os.path.join(root, file)
                try:
                    with open(file_path, 'r', encoding='utf-8') as f:
                        content = f.read()
                        # Be very permissive with search to catch anything
                        if 'Kahraman Ekle' in content and 'class SplashScreen' in content:
                            found_snippets.append((file_path, content, os.path.getmtime(file_path)))
                except:
                    pass

# Sort by modification time
found_snippets.sort(key=lambda x: x[2], reverse=True)

with open(output_path, 'w', encoding='utf-8') as f:
    if found_snippets:
        f.write(found_snippets[0][1])
        print(f"SUCCESS: Found in {found_snippets[0][0]}")
    else:
        print("FAILED: Completely failed to find Kahraman Ekle in any history.")
