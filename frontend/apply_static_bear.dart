import 'dart:io';

void main() {
  final directory = Directory('lib/presentation/screens');
  final files = directory.listSync().whereType<File>().where((file) => file.path.endsWith('_selection_screen.dart')).toList();

  for (var file in files) {
    String content = file.readAsStringSync();

    // waving_bear.gif'i static_bear.png ile değiştir
    content = content.replaceAll(
      "'assets/images/waving_bear.gif'",
      "'assets/images/static_bear.png'", 
    );

    file.writeAsStringSync(content);
    print('Updated bear image in ${file.path}');
  }
  print('All done!');
}
