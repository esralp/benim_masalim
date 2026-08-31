import glob

files = glob.glob(r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens\*.dart')

for filepath in files:
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
        
    original_content = content
    needs_save = False

    if 'TextField(' in content or 'TextFormField(' in content:
        
        # Make sure services.dart is imported
        if 'package:flutter/services.dart' not in content:
            # Find the last import and insert it after (manual simple parsing)
            lines = content.split('\n')
            last_import_index = -1
            for i, line in enumerate(lines):
                if line.startswith('import '):
                    last_import_index = i
            
            if last_import_index != -1:
                lines.insert(last_import_index + 1, "import 'package:flutter/services.dart';")
                content = '\n'.join(lines)
        
        # Only modify if not already modified
        if 'maxLength: 30' not in content:
            replacement_tf = r"""TextField(
                                  maxLength: 30,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ\s]')),
                                  ],"""
            
            replacement_tff = r"""TextFormField(
                                  maxLength: 30,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ\s]')),
                                  ],"""
                                  
            content = content.replace('TextField(', replacement_tf)
            content = content.replace('TextFormField(', replacement_tff)
            
            needs_save = True

    if needs_save and content != original_content:
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f"Updated {filepath}")
