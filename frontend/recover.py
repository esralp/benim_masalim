import json
import os

transcript_path = r'C:\Users\esgng\.gemini\antigravity\brain\dc251650-9eb9-4c06-a208-c0f3194d513b\.system_generated\logs\transcript_full.jsonl'
output_path = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\recovery_dump.txt'

found_snippets = []

with open(transcript_path, 'r', encoding='utf-8') as f:
    for line in f:
        try:
            entry = json.loads(line)
            if 'content' in entry and entry['content'] and 'splash_screen.dart' in entry['content']:
                if 'Kahraman Ekle' in entry['content']:
                    found_snippets.append(entry['content'])
            if 'tool_calls' in entry and entry['tool_calls']:
                for tc in entry['tool_calls']:
                    if tc['name'] == 'write_to_file' and 'splash_screen.dart' in str(tc['args']):
                        found_snippets.append(str(tc['args']))
                    if tc['name'] == 'replace_file_content' and 'splash_screen.dart' in str(tc['args']):
                        found_snippets.append(str(tc['args']))
        except Exception as e:
            pass

with open(output_path, 'w', encoding='utf-8') as f:
    for s in found_snippets:
        f.write("===================================================\n")
        f.write(s)
        f.write("\n")

print(f"Dumped {len(found_snippets)} snippets to recovery_dump.txt")
