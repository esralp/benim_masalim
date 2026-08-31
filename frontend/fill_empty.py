import os

base_dir = r'C:\Users\esgng\OneDrive\Desktop\benim_masalim\frontend\lib\presentation\screens'

empty_pattern = """  final List<Map<String, String>> _themes = [
    {}, {}, {},
    {}, {}, {},
    {}, {}, {},
  ];"""

replacements = {
    'location_selection_screen.dart': """  final List<Map<String, String>> _themes = [
    {'emoji': '🏰', 'name': 'Büyük Şato', 'color': '0xFFBA68C8'},
    {'emoji': '🏕️', 'name': 'Kamp', 'color': '0xFF81C784'},
    {'emoji': '🏝️', 'name': 'Issız Ada', 'color': '0xFFFFD54F'},
    {'emoji': '⛰️', 'name': 'Yüce Dağ', 'color': '0xFF90A4AE'},
    {'emoji': '🏙️', 'name': 'Şehir', 'color': '0xFF64B5F6'},
    {'emoji': '🏜️', 'name': 'Çöl', 'color': '0xFFFFB74D'},
    {'emoji': '🌋', 'name': 'Yanardağ', 'color': '0xFFE57373'},
    {'emoji': '🏡', 'name': 'Köy Evi', 'color': '0xFFA1887F'},
    {'emoji': '🏛️', 'name': 'Harabe', 'color': '0xFF7986CB'},
  ];""",
    
    'quest_selection_screen.dart': """  final List<Map<String, String>> _themes = [
    {'emoji': '👑', 'name': 'Kralı Kurtar', 'color': '0xFFFFD54F'},
    {'emoji': '🗺️', 'name': 'Hazine Bul', 'color': '0xFF81C784'},
    {'emoji': '🐉', 'name': 'Ejderhayı Yen', 'color': '0xFFE57373'},
    {'emoji': '🧩', 'name': 'Gizemi Çöz', 'color': '0xFF9575CD'},
    {'emoji': '🏃', 'name': 'Kaçış', 'color': '0xFF64B5F6'},
    {'emoji': '🛡️', 'name': 'Köyü Koru', 'color': '0xFF90A4AE'},
    {'emoji': '✨', 'name': 'Sihri Bul', 'color': '0xFFF06292'},
    {'emoji': '🤝', 'name': 'Barış Yap', 'color': '0xFF4DB6AC'},
    {'emoji': '🧭', 'name': 'Yolu Bul', 'color': '0xFFFFB74D'},
  ];""",
    
    'moral_selection_screen.dart': """  final List<Map<String, String>> _themes = [
    {'emoji': '💖', 'name': 'Sevgi', 'color': '0xFFF06292'},
    {'emoji': '🤝', 'name': 'Dostluk', 'color': '0xFF4DB6AC'},
    {'emoji': '🦁', 'name': 'Cesaret', 'color': '0xFFFFB74D'},
    {'emoji': '⚖️', 'name': 'Adalet', 'color': '0xFF9575CD'},
    {'emoji': '🧠', 'name': 'Akıl', 'color': '0xFF64B5F6'},
    {'emoji': '🌱', 'name': 'Sabır', 'color': '0xFF81C784'},
    {'emoji': '🤲', 'name': 'Yardımlaşma', 'color': '0xFFFFD54F'},
    {'emoji': '😇', 'name': 'İyilik', 'color': '0xFFE57373'},
    {'emoji': '🎯', 'name': 'Azim', 'color': '0xFF90A4AE'},
  ];""",
    
    'tone_selection_screen.dart': """  final List<Map<String, String>> _themes = [
    {'emoji': '😂', 'name': 'Komik', 'color': '0xFFFFD54F'},
    {'emoji': '🥺', 'name': 'Duygusal', 'color': '0xFFF06292'},
    {'emoji': '😎', 'name': 'Havalı', 'color': '0xFF64B5F6'},
    {'emoji': '👻', 'name': 'Korkunç', 'color': '0xFF9575CD'},
    {'emoji': '🚀', 'name': 'Heyecanlı', 'color': '0xFFFFB74D'},
    {'emoji': '🤔', 'name': 'Gizemli', 'color': '0xFF4DB6AC'},
    {'emoji': '😌', 'name': 'Sakin', 'color': '0xFF81C784'},
    {'emoji': '✨', 'name': 'Büyülü', 'color': '0xFFBA68C8'},
    {'emoji': '⚔️', 'name': 'Aksiyon', 'color': '0xFFE57373'},
  ];""",
    
    'weather_selection_screen.dart': """  final List<Map<String, String>> _themes = [
    {'emoji': '☀️', 'name': 'Güneşli', 'color': '0xFFFFD54F'},
    {'emoji': '🌧️', 'name': 'Yağmurlu', 'color': '0xFF64B5F6'},
    {'emoji': '❄️', 'name': 'Karlı', 'color': '0xFF81D4FA'},
    {'emoji': '☁️', 'name': 'Bulutlu', 'color': '0xFF90A4AE'},
    {'emoji': '🌩️', 'name': 'Fırtınalı', 'color': '0xFF9575CD'},
    {'emoji': '🌬️', 'name': 'Rüzgarlı', 'color': '0xFF4DB6AC'},
    {'emoji': '🌸', 'name': 'İlkbahar', 'color': '0xFFF06292'},
    {'emoji': '🍂', 'name': 'Sonbahar', 'color': '0xFFFFB74D'},
    {'emoji': '🔥', 'name': 'Sıcak', 'color': '0xFFE57373'},
  ];""",
    
    'character_selection_screen.dart': """  final List<Map<String, String>> _themes = [
    {'emoji': '🐶', 'name': 'Köpek', 'color': '0xFFA1887F'},
    {'emoji': '🐱', 'name': 'Kedi', 'color': '0xFFFFB74D'},
    {'emoji': '🐰', 'name': 'Tavşan', 'color': '0xFFF8BBD0'},
    {'emoji': '🦊', 'name': 'Tilki', 'color': '0xFFFF8A65'},
    {'emoji': '🐻', 'name': 'Ayı', 'color': '0xFF795548'},
    {'emoji': '🦄', 'name': 'Tekboynuz', 'color': '0xFFBA68C8'},
    {'emoji': '🤖', 'name': 'Robot', 'color': '0xFF90A4AE'},
    {'emoji': '👽', 'name': 'Uzaylı', 'color': '0xFF81C784'},
    {'emoji': '🧙', 'name': 'Büyücü', 'color': '0xFF9575CD'},
  ];"""
}

for filename, new_content in replacements.items():
    filepath = os.path.join(base_dir, filename)
    with open(filepath, 'r', encoding='utf-8') as f:
        content = f.read()
    
    # Try multiple ways to replace the empty list due to formatting/whitespace differences
    import re
    # Match final List<Map<String, String>> _themes = [ ... ]; exactly even with varying whitespace
    pattern = re.compile(r'final List<Map<String, String>> _themes = \[\s*\{\}, \{\}, \{\},\s*\{\}, \{\}, \{\},\s*\{\}, \{\}, \{\},\s*\];', re.MULTILINE)
    
    if pattern.search(content):
        content = pattern.sub(new_content, content)
        with open(filepath, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f"Filled: {filename}")
    else:
        print(f"Could not find empty list in: {filename}")
