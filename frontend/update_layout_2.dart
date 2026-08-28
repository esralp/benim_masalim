import 'dart:io';

void main() {
  // 1. Selection Screens Güncellemeleri
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Üstteki boşluğu azalt (1 2 3 sayılarını yukarı çek)
    content = content.replaceAll(
      'const SizedBox(height: 40)',
      'const SizedBox(height: 25)', 
    );

    // Geri butonunu yukarı çek
    content = content.replaceAll(
      'top: 45,',
      'top: 30,', 
    );

    // Rafı ve butonu yukarı çek
    content = content.replaceAll(
      'padding: const EdgeInsets.only(top: 105)',
      'padding: const EdgeInsets.only(top: 85)', 
    );

    file.writeAsStringSync(content);
    print('Updated layout in ${file.path}');
  }

  // 2. Parchment Banner Güncellemeleri
  final bannerFile = File('lib/presentation/widgets/parchment_banner.dart');
  if (bannerFile.existsSync()) {
    String content = bannerFile.readAsStringSync();
    
    // Kağıt boyutunu küçült
    content = content.replaceAll('width: w * 0.95', 'width: w * 0.85');
    
    // Yazı boyutlarını kağıda orantılı küçült
    content = content.replaceAll('fontSize: 26', 'fontSize: 24');
    content = content.replaceAll('fontSize: 15', 'fontSize: 14');
    
    bannerFile.writeAsStringSync(content);
    print('Updated parchment_banner.dart');
  }

  print('All done!');
}
