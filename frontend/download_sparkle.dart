import 'dart:io';
import 'dart:convert';

void main() async {
  print("Searching Freesound for a magic sparkle sound...");
  final url = Uri.parse("https://freesound.org/search/?q=magic+sparkle+chime");
  final request = await HttpClient().getUrl(url);
  request.headers.add('User-Agent', 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)');
  final response = await request.close();
  final html = await response.transform(utf8.decoder).join();
  
  final regex = RegExp(r'data-mp3="([^"]+)"');
  final match = regex.firstMatch(html);
  
  if (match != null) {
    String mp3Url = match.group(1)!;
    if (!mp3Url.startsWith('http')) {
      mp3Url = "https://freesound.org" + mp3Url;
    }
    
    print("Found magic sparkle sound! URL: $mp3Url");
    
    final req2 = await HttpClient().getUrl(Uri.parse(mp3Url));
    req2.headers.add('User-Agent', 'Mozilla/5.0');
    final res2 = await req2.close();
    
    final bytes = await res2.fold<List<int>>(<int>[], (list, data) => list..addAll(data));
    
    final dir = Directory('assets/sounds');
    if (!dir.existsSync()) dir.createSync(recursive: true);
    
    File('assets/sounds/sparkle.mp3').writeAsBytesSync(bytes);
    print("Successfully downloaded and saved sparkle.mp3");
  } else {
    print("Failed to find preview URL in HTML.");
  }
}
