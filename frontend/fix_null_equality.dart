import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    final oldStr = "Widget itemWidget = _droppedTheme == theme['name'] ? const SizedBox(width: 110, height: 110) : SizedBox(";
    final newStr = "Widget itemWidget = (_droppedTheme != null && theme['name'] != null && _droppedTheme == theme['name']) ? const SizedBox(width: 110, height: 110) : SizedBox(";

    if (content.contains(oldStr)) {
      content = content.replaceAll(oldStr, newStr);
      print('Fixed null equality bug in ${file.path}');
    } else {
      print('Warning: String not found in ${file.path}');
    }

    file.writeAsStringSync(content);
  }
  print('All done!');
}
