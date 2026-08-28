import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Animasyon süresini 3500ms'den 6000ms'ye (6 saniye!) çıkaralım.
    content = content.replaceAll(
      'Duration(milliseconds: 3500)',
      'Duration(milliseconds: 6000)', 
    );

    file.writeAsStringSync(content);
    print('Slowed transition to 6000ms in ${file.path}');
  }
  print('All done!');
}
