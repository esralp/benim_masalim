import json

transcript_path = r'C:\Users\esgng\.gemini\antigravity\brain\dc251650-9eb9-4c06-a208-c0f3194d513b\.system_generated\logs\transcript_full.jsonl'
output_path = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\recovery_dump_3.txt'

target_code = None

with open(transcript_path, 'r', encoding='utf-8') as f:
    for line in f:
        try:
            entry = json.loads(line)
            if 'tool_calls' in entry and entry['tool_calls']:
                for tc in entry['tool_calls']:
                    if tc['name'] == 'write_to_file' and 'splash_screen.dart' in str(tc['args']):
                        target_code = tc['args']['CodeContent']
        except Exception as e:
            pass

if target_code:
    with open(r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens\splash_screen.dart', 'w', encoding='utf-8') as f:
        f.write(target_code)
    print("SUCCESS: Restored splash_screen.dart from transcript memory!")
else:
    print("FAILED: Could not find the full file code in transcript memory.")
