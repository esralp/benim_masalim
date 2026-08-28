import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Future.delayed satırını ve bitişindeki }); satırını kaldıralım.
    // Başlangıç: Future.delayed(const Duration(milliseconds: 600), () {
    // Ancak Future.delayed birden fazla satıra bölünmüş olabilir ya da tek satırda olabilir.
    // Regex ile silelim:
    final startDelay = RegExp(r'Future\.delayed\(const Duration\(milliseconds: 600\),\s*\(\)\s*\{');
    content = content.replaceAll(startDelay, '');

    // Ve Navigator.push'ın kapanışındaki });'yi kaldıralım.
    // En son } ); ifadesi transitionDuration sonrasındadır.
    // transitionDuration: const Duration(milliseconds: 1800),
    //                                 ),
    //                               );
    // });
    final endDelay = RegExp(r'(\s*\);\s*)\}\);');
    content = content.replaceAllMapped(endDelay, (match) {
      return match.group(1)!;
    });
    
    // Ayrıca daha önce eklediğimiz 1000ms'lik bir Future.delayed varsa onu da temizleyelim
    final startDelay1000 = RegExp(r'Future\.delayed\(const Duration\(milliseconds: 1000\),\s*\(\)\s*\{');
    content = content.replaceAll(startDelay1000, '');

    // 2. Animasyon süresini 1800ms'den 3500ms'ye çıkaralım (Çok yavaş)
    content = content.replaceAll(
      'Duration(milliseconds: 1800)',
      'Duration(milliseconds: 3500)', 
    );
    // Ayrıca 900ms kalan varsa onları da 3500ms yapalım
    content = content.replaceAll(
      'Duration(milliseconds: 900)',
      'Duration(milliseconds: 3500)', 
    );

    file.writeAsStringSync(content);
    print('Removed delay and slowed transition in ${file.path}');
  }
  print('All done!');
}
