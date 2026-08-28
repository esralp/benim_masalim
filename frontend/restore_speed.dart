import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Animasyon süresini 2500ms'den 10000ms'ye (10 saniye) geri alalım.
    content = content.replaceAll(
      'Duration(milliseconds: 2500)',
      'Duration(milliseconds: 10000)', 
    );

    file.writeAsStringSync(content);
    print('Restored transition to 10000ms in ${file.path}');
  }
  print('All done!');
}
