import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Hatalı eklenen }); ifadesini sil
    // Regex ile: curve = CurvedAnimation(...);\s*});
    final badRegex = RegExp(r'(var curve = CurvedAnimation\(parent: animation, curve: Curves\.easeInOutCubic\);)\s*\}\);');
    content = content.replaceAllMapped(badRegex, (match) {
      return match.group(1)!;
    });

    // 2. Eksik olan }); ifadesini Navigator.push(...) bloğunun sonuna ekle
    // Hatalı betik, transitionDuration: const Duration(milliseconds: 1800), ), ); sonrasına }); eklememişti.
    // Eğer daha önce eklenmemişse ekleyelim. (Çift eklememek için kontrol edelim, gerçi daha önce hiç eklenmedi)
    
    // Şunu arıyoruz:
    // transitionDuration: const Duration(milliseconds: 1800),
    //                                 ),
    //                               );
    
    final endRegex = RegExp(r'(transitionDuration: const Duration\(milliseconds: 1800\),\s*\),\s*\);)(?!\s*\}\);)');
    content = content.replaceAllMapped(endRegex, (match) {
      return '${match.group(1)}\n});';
    });

    file.writeAsStringSync(content);
    print('Fixed ${file.path}');
  }
  print('All done!');
}
