import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Süreyi Uzat
    content = content.replaceAll(
      'Duration(milliseconds: 1200)',
      'Duration(milliseconds: 1800)',
    );

    // 2. Navigator.push etrafına gecikme ekle
    // Basit bir yöntem: Sadece `Navigator.push(` metnini değiştirelim, 
    // ve sonra dosyadaki kapanışını bulup ayarlayalım.
    // Ancak en kolayı Regex kullanmaktır.
    
    // Eğer daha önce eklenmemişse ekle:
    if (!content.contains('Future.delayed(const Duration(milliseconds: 1000)')) {
      // Dart'ta RegExp ile Navigator.push( ... ); bloğunu bulalım.
      // Eşleşme, noktali virgül ile biten bir Navigator.push fonksiyonu olacak.
      final regExp = RegExp(r'(Navigator\.push\([\s\S]*?;\s*\n*)');
      
      content = content.replaceAllMapped(regExp, (match) {
        // match.group(1) bize tüm Navigator.push(...) bloğunu verir.
        return 'Future.delayed(const Duration(milliseconds: 1000), () {\n${match.group(1)}});\n';
      });
    }

    file.writeAsStringSync(content);
    print('Updated ${file.path}');
  }
  print('All done!');
}
