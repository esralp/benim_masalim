import os
import glob
import re

files = glob.glob("*.dart")

for file in files:
    with open(file, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # We want to find a literal newline or \r\n inside the subtitle string and escape it
    # We can match: subtitle: 'Hadi, ayıcığın sihirli kazanına(\r?\n)(.*?)',
    # And replace with: subtitle: 'Hadi, ayıcığın sihirli kazanına\\n\2',
    
    content = re.sub(r"subtitle: 'Hadi, ayıcığın sihirli kazanına\r?\n(.*?)',", r"subtitle: 'Hadi, ayıcığın sihirli kazanına\\n\1',", content)
    
    with open(file, 'w', encoding='utf-8') as f:
        f.write(content)
