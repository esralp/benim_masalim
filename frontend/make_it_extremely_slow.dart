import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Animasyon süresini 6000ms'den 10000ms'ye (10 saniye!) çıkaralım.
    content = content.replaceAll(
      'Duration(milliseconds: 6000)',
      'Duration(milliseconds: 10000)', 
    );

    file.writeAsStringSync(content);
    print('Slowed transition to 10000ms in ${file.path}');
  }
  print('All done!');
}
