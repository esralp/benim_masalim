import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // import math eklendi mi kontrol edelim (pi için)
    if (!content.contains("import 'dart:math' as math;")) {
      content = content.replaceFirst(
        "import 'package:flutter/material.dart';",
        "import 'dart:math' as math;\nimport 'package:flutter/material.dart';"
      );
    }

    // Süreyi biraz hızlandıralım ki kitap çevirme hantal durmasın
    content = content.replaceAll(
      'Duration(milliseconds: 800)',
      'Duration(milliseconds: 900)', 
    );
    // Varsa 1800 de kalanları 900 yap
    content = content.replaceAll(
      'Duration(milliseconds: 1800)',
      'Duration(milliseconds: 900)', 
    );

    // Transitions builder'ı kitap çevirme efekti (3D Flip) ile değiştirelim
    final regExp = RegExp(
      r'transitionsBuilder:\s*\(context,\s*animation,\s*secondaryAnimation,\s*child\)\s*\{[\s\S]*?return\s*FadeTransition\([\s\S]*?;\s*\},',
    );

    final replacement = '''transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                    var curve = CurvedAnimation(parent: animation, curve: Curves.easeInOutCubic);
                                    return AnimatedBuilder(
                                      animation: curve,
                                      builder: (context, child) {
                                        // 3 Boyutlu sayfa çevirme (Page Turn / Flip) efekti
                                        final angle = (1 - curve.value) * (math.pi / 2);
                                        return Transform(
                                          transform: Matrix4.identity()
                                            ..setEntry(3, 2, 0.0015) // Perspektif (derinlik)
                                            ..rotateY(-angle), // Y ekseni etrafında döndür
                                          alignment: Alignment.centerRight, // Sayfanın sağdan çevrilmesi gibi
                                          child: child,
                                        );
                                      },
                                      child: child,
                                    );
                                  },''';

    if (regExp.hasMatch(content)) {
      content = content.replaceAll(regExp, replacement);
      print('Updated page turn in ${file.path}');
    } else {
      print('Warning: Regex match failed in ${file.path} (Maybe it still has SlideTransition?)');
      
      // Fallback for SlideTransition
      final regExpSlide = RegExp(
        r'transitionsBuilder:\s*\(context,\s*animation,\s*secondaryAnimation,\s*child\)\s*\{[\s\S]*?return\s*SlideTransition\([\s\S]*?;\s*\},',
      );
      if (regExpSlide.hasMatch(content)) {
        content = content.replaceAll(regExpSlide, replacement);
        print('Updated page turn (from Slide) in ${file.path}');
      }
    }

    file.writeAsStringSync(content);
  }
  print('All done!');
}
