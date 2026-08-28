import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Animasyon süresini 10000ms'den 20000ms'ye (YİRMİ SANİYE!) çıkaralım.
    content = content.replaceAll(
      'Duration(milliseconds: 10000)',
      'Duration(milliseconds: 20000)', 
    );

    file.writeAsStringSync(content);
    print('Slowed transition to 20000ms in ${file.path}');
  }
  print('All done!');
}
