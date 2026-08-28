import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Kazana atılan objeyi raftan gizle
    content = content.replaceAll(
      'Widget itemWidget = SizedBox(',
      'Widget itemWidget = _droppedTheme == theme[\'name\'] ? const SizedBox(width: 110, height: 110) : SizedBox(', 
    );

    // 2. Ayıcık animasyonunu duruma bağla
    final oldBear = '''Image.asset(
                                  'assets/images/animated_bear.gif', 
                                  width: 950,
                                  fit: BoxFit.contain,
                                )''';
    final newBear = '''Image.asset(
                                  _droppedTheme == null 
                                      ? 'assets/images/waving_bear.gif' 
                                      : 'assets/images/animated_bear.gif', 
                                  width: 950,
                                  fit: BoxFit.contain,
                                )''';
    content = content.replaceAll(oldBear, newBear);
    
    // Eski bear stringi _buildThemeCard içinde de olabilir, orası sürükleme animasyonu. Sadece onAccept içindeki builder kısmında varsa değişecek. ReplaceAll ikisini de değiştirir, bu harika. Waving bear sürüklenirken de kullanılacak.

    // 3. Page transition'u SlideTransition'a çevir (Kitap sayfası gibi kayma)
    // RegExp ile transitionsBuilder kısmını bulup değiştireceğiz.
    final transitionsRegex = RegExp(
      r'transitionsBuilder:\s*\(context,\s*animation,\s*secondaryAnimation,\s*child\)\s*\{.*?return\s+AnimatedBuilder\(.*?child:\s*child,\s*\);\s*\},\s*transitionDuration:\s*const\s*Duration\(milliseconds:\s*\d+\),',
      dotAll: true,
    );

    final newTransition = '''transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                    const begin = Offset(1.0, 0.0);
                                    const end = Offset.zero;
                                    var curve = Curves.easeInOutCubic;
                                    var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                                    return SlideTransition(
                                      position: animation.drive(tween),
                                      child: child,
                                    );
                                  },
                                  transitionDuration: const Duration(milliseconds: 800),''';

    if (transitionsRegex.hasMatch(content)) {
      content = content.replaceAll(transitionsRegex, newTransition);
    } else {
      print('Warning: Transitions block not found in ${file.path}');
    }

    file.writeAsStringSync(content);
    print('Updated ${file.path}');
  }
  print('All done!');
}
