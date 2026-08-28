import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Üst boşluğu (1, 2, 3... sayıları için) artır
    content = content.replaceAll(
      'const SizedBox(height: 10)',
      'const SizedBox(height: 40)',
    );

    // 2. Geri Dön butonunu sayıların indiği hizaya indir (16'dan 45'e)
    content = content.replaceAll(
      'top: 16,',
      'top: 45,',
    );

    // 3. En alttaki Kendi Temanı Yarat (vs) butonunu biraz yukarı taşı
    content = content.replaceAll(
      'offset: const Offset(0, -35)',
      'offset: const Offset(0, -60)',
    );

    file.writeAsStringSync(content);
    print('Layout updated in ${file.path}');
  }
  print('All done!');
}
