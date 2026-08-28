import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Animasyon süresini 900ms'den 1800ms'ye (1.8 saniye) çıkartalım
    // Kullanıcı çok daha yavaş bir geçiş istiyor.
    content = content.replaceAll(
      'Duration(milliseconds: 900)',
      'Duration(milliseconds: 1800)', 
    );
    
    // Eğer kazara 800ms kalan varsa onları da 1800ms yapalım
    content = content.replaceAll(
      'Duration(milliseconds: 800)',
      'Duration(milliseconds: 1800)', 
    );

    file.writeAsStringSync(content);
    print('Slowed down transition in ${file.path}');
  }
  print('All done!');
}
