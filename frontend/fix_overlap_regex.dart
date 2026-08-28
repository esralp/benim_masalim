import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // Padding ve Row başlangıcını değiştir
    final startRegex = RegExp(r'return\s+Padding\(\s*padding:\s*const\s*EdgeInsets\.only\(bottom:\s*16\),\s*child:\s*Row\(');
    
    final newStart = '''return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 60, right: 60),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(''';

    if (startRegex.hasMatch(content)) {
      content = content.replaceFirst(startRegex, newStart);
      
      // Kapanış parantezini ekle
      // _buildProgressIndicator metodunun sonundaki:
      //        }),
      //       ),
      //     );
      //   }
      final endRegex = RegExp(r'\}\),\s*\),\s*\);\s*\}');
      
      final newEnd = '''}),
      ),
      ),
    );
  }''';
      
      content = content.replaceFirst(endRegex, newEnd);
      print('Fixed overlap in ${file.path}');
    } else {
      print('Warning: Pattern not found in ${file.path}');
    }

    file.writeAsStringSync(content);
  }
  print('All done!');
}
