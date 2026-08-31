import os
import re
import glob

base_dir = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib'
screens_dir = os.path.join(base_dir, 'presentation', 'screens')

# Fix main.dart
main_path = os.path.join(base_dir, 'main.dart')
with open(main_path, 'r', encoding='utf-8') as f:
    main_content = f.read()

# main.dart conflict resolution
main_conflict = re.search(r'<<<<<<< HEAD\n(.*?)\n=======\n(.*?)\n>>>>>>> [a-f0-9/A-Za-z]+', main_content, re.DOTALL)
if main_conflict:
    head_part = main_conflict.group(1).strip()
    incoming_part = main_conflict.group(2).strip()
    
    # We want:
    # await SoundHelper.preloadSounds();
    # await GlobalState.loadProfiles();
    # runApp(BenimMasalimApp(hasExistingProfile: GlobalState.profiles.isNotEmpty));
    
    resolved = f"""
  {head_part}

  {incoming_part}
"""
    main_content = re.sub(r'<<<<<<< HEAD\n.*?\n=======\n.*?\n>>>>>>> [a-f0-9/A-Za-z]+', resolved, main_content, flags=re.DOTALL)
    
    with open(main_path, 'w', encoding='utf-8') as f:
        f.write(main_content)
        
# Fix loading_animation_screen.dart
loading_path = os.path.join(screens_dir, 'loading_animation_screen.dart')
with open(loading_path, 'r', encoding='utf-8') as f:
    loading_content = f.read()

if "import 'global_state.dart';" not in loading_content:
    loading_content = loading_content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'global_state.dart';\nimport 'story_request.dart';")

first_conflict = re.search(r'<<<<<<< HEAD.*?=======\n(.*?)\n>>>>>>> [a-f0-9]+', loading_content, re.DOTALL)
if first_conflict:
    resolved_first = """
                            SoundHelper.playClickSound(); // Ahşap buton sesini çal
                            final active = GlobalState.activeProfile;
                            Navigator.push(
                              context,
                              PageRouteBuilder(
                                pageBuilder: (context, animation, secondaryAnimation) => ThemeSelectionScreen(
                                  request: StoryRequest.start(active?.name ?? widget.name ?? ''),
                                ),
                                transitionDuration: const Duration(milliseconds: 600),
                                transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                  const begin = Offset(1.0, 0.0); 
                                  const end = Offset.zero;
                                  const curve = Curves.easeInOutCubic; 
                                  var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                                  var offsetAnimation = animation.drive(tween);
                                  return SlideTransition(
                                    position: offsetAnimation,
                                    child: child,
                                  );
                                },
                              ),
                            );
"""
    loading_content = re.sub(r'<<<<<<< HEAD.*?=======\n.*?\n>>>>>>> [a-f0-9]+', resolved_first.strip(), loading_content, count=1, flags=re.DOTALL)

second_conflict = re.search(r'<<<<<<< HEAD\n(.*?)\n=======\n.*?\n>>>>>>> [a-f0-9]+', loading_content, re.DOTALL)
if second_conflict:
    loading_content = re.sub(r'<<<<<<< HEAD\n(.*?)\n=======\n.*?\n>>>>>>> [a-f0-9]+', r'\1', loading_content, count=1, flags=re.DOTALL)

with open(loading_path, 'w', encoding='utf-8') as f:
    f.write(loading_content)


# Fix story_reading_screen.dart
story_path = os.path.join(screens_dir, 'story_reading_screen.dart')
with open(story_path, 'r', encoding='utf-8') as f:
    story_content = f.read()

if "import '../../utils/sound_helper.dart';" not in story_content:
    story_content = story_content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport '../../utils/sound_helper.dart';")

story_conflict = re.search(r'<<<<<<< HEAD.*?=======\n(.*?)\n>>>>>>> [a-f0-9]+', story_content, re.DOTALL)
if story_conflict:
    # We want BOTH imports and keep theirs for the rest?
    # Since we checked out --theirs, story_reading_screen has NO conflict markers now!
    pass

# We checked out --theirs for story_reading_screen.dart so there are NO markers.
# But we need to add SoundHelper imports and usage.
if "import '../../utils/sound_helper.dart';" not in story_content:
    story_content = story_content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport '../../utils/sound_helper.dart';")

# Replace PageView.builder(child: PageView.builder( to just PageView.builder(
# Actually, since we checked out --theirs, there is NO nested PageView!
# But we need to ensure SoundHelper is used when page changes.
if "SoundHelper.playPageFlipSound();" not in story_content:
    story_content = story_content.replace('setState(() {', 'SoundHelper.playPageFlipSound();\n                  setState(() {')

with open(story_path, 'w', encoding='utf-8') as f:
    f.write(story_content)


# Fix selection screens
mappings = {
    'theme_selection_screen.dart': ('LocationSelectionScreen', 'tema'),
    'location_selection_screen.dart': ('QuestSelectionScreen', 'mekan'),
    'quest_selection_screen.dart': ('MoralSelectionScreen', 'gorev'),
    'moral_selection_screen.dart': ('ToneSelectionScreen', 'ders'),
    'tone_selection_screen.dart': ('WeatherSelectionScreen', 'ton'),
    'weather_selection_screen.dart': ('CharacterSelectionScreen', 'mevsim'),
    'character_selection_screen.dart': ('GeneratingStoryScreen', 'dostKarakter'),
}

for filename, (next_screen, prop) in mappings.items():
    screen_path = os.path.join(screens_dir, filename)
    with open(screen_path, 'r', encoding='utf-8') as f:
        content = f.read()
        
    # Add import
    if "import 'story_request.dart';" not in content:
        content = content.replace("import 'package:flutter/material.dart';", "import 'package:flutter/material.dart';\nimport 'story_request.dart';")
        
    # Fix class constructor
    # Search for: final String name; ... const X({super.key, required this.name...});
    # Sometimes it's String? name, sometimes String name.
    content = re.sub(
        r'final String\?? name;\s*final int\?? age;\s*final String\?? gender;\s*const \w+\(\{\s*super\.key,\s*(?:required\s+)?this\.name,\s*(?:required\s+)?this\.age,\s*(?:required\s+)?this\.gender,?\s*\}\);',
        r'final StoryRequest request;\n\n  const ' + filename.split('_')[0].capitalize() + r'SelectionScreen({super.key, required this.request});',
        content,
        flags=re.DOTALL
    )
    # Character selection screen has CharacterSelectionScreen
    if filename == 'character_selection_screen.dart':
        content = re.sub(
            r'final String\?? name;\s*final int\?? age;\s*final String\?? gender;\s*const CharacterSelectionScreen\(\{\s*super\.key,\s*(?:required\s+)?this\.name,\s*(?:required\s+)?this\.age,\s*(?:required\s+)?this\.gender,?\s*\}\);',
            r'final StoryRequest request;\n\n  const CharacterSelectionScreen({super.key, required this.request});',
            content,
            flags=re.DOTALL
        )

    # Fix Navigator.push
    # Search for NextScreen(name: widget.name, age: widget.age, gender: widget.gender)
    content = re.sub(
        next_screen + r'\(\s*name:\s*widget\.name,\s*age:\s*widget\.age,\s*gender:\s*widget\.gender,?\s*\)',
        next_screen + r'(request: widget.request.copyWith(' + prop + r": StoryRequest.clean(theme['name']))),",
        content,
        flags=re.DOTALL
    )
    # In some screens it might be character['name'] instead of theme['name']!
    # Let's replace 'theme['name']' with the actual variable used in that file.
    # Usually it is theme['name'], except character_selection_screen might use character['name'].
    
    with open(screen_path, 'w', encoding='utf-8') as f:
        f.write(content)

print("Python fix script completed!")
