import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    final bearRegex = RegExp(r"Image\.asset\(\s*'assets/images/animated_bear\.gif',\s*width:\s*950,\s*fit:\s*BoxFit\.contain,\s*\)");
    final newBear = '''Image.asset(
                                  _droppedTheme == null 
                                      ? 'assets/images/waving_bear.gif' 
                                      : 'assets/images/animated_bear.gif', 
                                  width: 950,
                                  fit: BoxFit.contain,
                                )''';

    if (bearRegex.hasMatch(content)) {
      content = content.replaceFirst(bearRegex, newBear);
      print('Updated bear in ${file.path}');
    } else {
      print('Warning: bear pattern not found in ${file.path}');
    }

    file.writeAsStringSync(content);
  }
  print('All done!');
}
