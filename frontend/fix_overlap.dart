import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // 1. Padding'e sol-sağ 60 birim boşluk ekle ve FittedBox başlat
    final originalStart = '''    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(''';
    
    final newStart = '''    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 60, right: 60),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(''';

    if (content.contains(originalStart)) {
      content = content.replaceFirst(originalStart, newStart);
      
      // 2. FittedBox'ın kapanış parantezini ekle
      // Row'un bittiği yeri bulup sonuna ), eklememiz gerekiyor.
      // _buildProgressIndicator metodunun sonundaki:
      //        }),
      //       ),
      //     );
      //   }
      // Şeklindeki kısmı bulup araya bir tane daha ), ekleyeceğiz.
      final originalEnd = '''        }),
      ),
    );
  }''';
      
      final newEnd = '''        }),
      ),
      ),
    );
  }''';
      
      content = content.replaceFirst(originalEnd, newEnd);
      print('Fixed overlap in ${file.path}');
    } else {
      print('Warning: Pattern not found in ${file.path}');
    }

    file.writeAsStringSync(content);
  }
  print('All done!');
}
