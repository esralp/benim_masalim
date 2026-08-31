import glob
import re

files = glob.glob(r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens\*.dart')

for filepath in files:
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
        
    original_content = content
    needs_save = False

    # Check if there is any TextField or TextFormField
    if 'TextField(' in content or 'TextFormField(' in content:
        
        # Make sure services.dart is imported
        if 'package:flutter/services.dart' not in content:
            # Find the last import and insert it after
            import_match = list(re.finditer(r'^import .*;$', content, re.MULTILINE))
            if import_match:
                last_import = import_match[-1]
                content = content[:last_import.end()] + "\nimport 'package:flutter/services.dart';" + content[last_import.end():]
        
        # For TextField
        # Add maxLength: 30, and inputFormatters
        replacement = r"""TextField(
                                  maxLength: 30,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ\s]')),
                                  ],"""
        
        # Use regex to find TextField( that doesn't already have maxLength
        if 'maxLength: 30' not in content:
            content = re.sub(r'TextField\(', replacement, content)
            
            # For TextFormField
            form_replacement = r"""TextFormField(
                                  maxLength: 30,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ\s]')),
                                  ],"""
            content = re.sub(r'TextFormField\(', form_replacement, content)
            
            needs_save = True

    if needs_save and content != original_content:
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f"Updated {filepath}")
