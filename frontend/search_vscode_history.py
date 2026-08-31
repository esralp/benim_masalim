import os

history_dir = r'C:\Users\esgng\AppData\Roaming\Code\User\History'
output_path = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\vscode_history_dump.txt'

found_files = []

if os.path.exists(history_dir):
    for root, dirs, files in os.walk(history_dir):
        for file in files:
            file_path = os.path.join(root, file)
            # Skip entries.json
            if file == 'entries.json':
                continue
            try:
                with open(file_path, 'r', encoding='utf-8') as f:
                    content = f.read()
                    if 'Kahraman Ekle' in content and 'splash_screen.dart' not in content: 
                        # We just want files that contain the exact button code
                        # Checking for "Kahraman Ekle" since it's unique
                        if 'assets/images/buton_kendi_tema.png' in content:
                            found_files.append((file_path, content))
            except:
                pass

# Sort by modification time to get the latest
found_files.sort(key=lambda x: os.path.getmtime(x[0]), reverse=True)

with open(output_path, 'w', encoding='utf-8') as f:
    if found_files:
        f.write(found_files[0][1]) # Write the contents of the most recent one
        print(f"SUCCESS: Found {len(found_files)} backups in VS Code history! Restored the latest one to vscode_history_dump.txt")
    else:
        print("FAILED: No backups containing the Kahraman Ekle button found in VS Code history.")
