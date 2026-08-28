import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Perspektif (göze doğru büyüme) efektini çok çok azaltalım.
    // 0.0015 aşırı bir değerdi ve sayfanın sol ucu ekrandan taşıp izleyicinin gözüne giriyordu.
    // Bunu 0.0002 gibi çok hafif ve zarif bir değere çekelim.
    content = content.replaceAll(
      '..setEntry(3, 2, 0.0015)',
      '..setEntry(3, 2, 0.0002)', 
    );

    // 2. Süreyi 20 saniyeden makul derecede yavaş olan 2.5 saniyeye (2500ms) çekelim.
    // 20 saniye gerçekten çok uzundu :)
    content = content.replaceAll(
      'Duration(milliseconds: 20000)',
      'Duration(milliseconds: 2500)', 
    );
    // 10000 veya başka kalan değerler varsa onları da değiştirelim (her ihtimale karşı)
    content = content.replaceAll(
      'Duration(milliseconds: 10000)',
      'Duration(milliseconds: 2500)', 
    );

    file.writeAsStringSync(content);
    print('Fixed perspective and set duration to 2500ms in ${file.path}');
  }
  print('All done!');
}
