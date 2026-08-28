import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Navigator.push çağrısının bittiği yeri bulup .then() ekleyeceğiz
    // Şu andaki kod:
    //                                   transitionDuration: const Duration(milliseconds: 800),
    //                                 ),
    //                               );
    //
    //                             },
    
    final searchPattern = '''                                  transitionDuration: const Duration(milliseconds: 800),
                                ),
                              );''';
                              
    final replacement = '''                                  transitionDuration: const Duration(milliseconds: 800),
                                ),
                              ).then((_) {
                                // Kullanıcı geri tuşuna basıp bu sayfaya dönerse, 
                                // rafı ve ayıcığı eski haline (seçim yapılmamış duruma) döndür
                                if (mounted) {
                                  setState(() {
                                    _droppedTheme = null;
                                  });
                                }
                              });''';

    if (content.contains(searchPattern)) {
      content = content.replaceFirst(searchPattern, replacement);
      print('Fixed back navigation state reset in ${file.path}');
    } else {
      print('Warning: Navigator.push pattern not found in ${file.path}');
    }

    file.writeAsStringSync(content);
  }
  print('All done!');
}
