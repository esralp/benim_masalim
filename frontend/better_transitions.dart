import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Süreyi 1800'den 800'e indirelim
    content = content.replaceAll(
      'Duration(milliseconds: 1800)',
      'Duration(milliseconds: 800)',
    );

    // 2. Future.delayed süresini 1000'den 600'e indirelim
    content = content.replaceAll(
      'Duration(milliseconds: 1000)',
      'Duration(milliseconds: 600)',
    );

    // 3. transitionsBuilder bloğunu sadece FadeTransition yapalım
    // Mevcut blok:
    // transitionsBuilder: (context, animation, secondaryAnimation, child) {
    //   var curve = CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic);
    //   return SlideTransition(
    //      ...
    //   );
    // },
    
    // Regex ile transitionsBuilder'dan bitişine kadar olan kısmı değiştirelim.
    // Başlangıç: transitionsBuilder: (context, animation, secondaryAnimation, child) {
    // Bitiş: }, (sonra transitionDuration geliyor)
    
    final regExp = RegExp(
      r'transitionsBuilder:\s*\(context,\s*animation,\s*secondaryAnimation,\s*child\)\s*\{[\s\S]*?return\s*SlideTransition\([\s\S]*?;\s*\},',
    );

    final replacement = '''transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                    var curve = CurvedAnimation(parent: animation, curve: Curves.easeInOut);
                                    return FadeTransition(
                                      opacity: curve,
                                      child: child,
                                    );
                                  },''';

    if (regExp.hasMatch(content)) {
      content = content.replaceAll(regExp, replacement);
    } else {
      print('Warning: Regex match failed in ${file.path}');
    }

    file.writeAsStringSync(content);
    print('Updated transitions in ${file.path}');
  }
  print('All done!');
}
