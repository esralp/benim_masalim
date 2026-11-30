/// 7 seçim ekranı boyunca (Tema -> Mekan -> Görev -> Ders -> Ton -> Mevsim ->
/// Karakter) çocuğun bilgisini ve kullanıcının yaptığı seçimleri bir arada
/// taşıyan tek bir paket. Her ekran kendi seçimini ekleyip bir sonrakine
/// devrediyor (copyWith ile).
class StoryRequest {
  final String childId;
  final String name;
  final int age;
  final String gender;
  final String? tema;
  final String? mekan;
  final String? gorev;
  final String? ders;
  final String? ton;
  final String? mevsim;
  final String? dostKarakter;
  /// Kullanıcı herhangi bir adımda "Kendi ... Yarat" ile kendi değerini
  /// yazdı mı? (Detay Avcısı başarımı için.)
  final bool usedCustomInput;

  const StoryRequest({
    required this.childId,
    required this.name,
    required this.age,
    required this.gender,
    this.tema,
    this.mekan,
    this.gorev,
    this.ders,
    this.ton,
    this.mevsim,
    this.dostKarakter,
    this.usedCustomInput = false,
  });

  /// Kaydedilmemiş masalın taslağında saklanır (yalnızca telefonda).
  Map<String, dynamic> toJson() => {
        'childId': childId,
        'name': name,
        'age': age,
        'gender': gender,
        'tema': tema,
        'mekan': mekan,
        'gorev': gorev,
        'ders': ders,
        'ton': ton,
        'mevsim': mevsim,
        'dostKarakter': dostKarakter,
        'usedCustomInput': usedCustomInput,
      };

  factory StoryRequest.fromJson(Map<String, dynamic> json) => StoryRequest(
        childId: json['childId'] as String,
        name: json['name'] as String,
        age: json['age'] as int,
        gender: json['gender'] as String,
        tema: json['tema'] as String?,
        mekan: json['mekan'] as String?,
        gorev: json['gorev'] as String?,
        ders: json['ders'] as String?,
        ton: json['ton'] as String?,
        mevsim: json['mevsim'] as String?,
        dostKarakter: json['dostKarakter'] as String?,
        usedCustomInput: json['usedCustomInput'] == true,
      );

  StoryRequest copyWith({
    String? tema,
    String? mekan,
    String? gorev,
    String? ders,
    String? ton,
    String? mevsim,
    String? dostKarakter,
    bool? usedCustomInput,
  }) {
    return StoryRequest(
      childId: childId,
      name: name,
      age: age,
      gender: gender,
      tema: tema ?? this.tema,
      mekan: mekan ?? this.mekan,
      gorev: gorev ?? this.gorev,
      ders: ders ?? this.ders,
      ton: ton ?? this.ton,
      mevsim: mevsim ?? this.mevsim,
      dostKarakter: dostKarakter ?? this.dostKarakter,
      usedCustomInput: usedCustomInput ?? this.usedCustomInput,
    );
  }

  /// Rafta gösterirken elle bölünmüş isimlerdeki (\n) satır sonlarını
  /// temizler; backend'e ve kütüphane başlığına düz yazı gider.
  static String clean(String? value) => (value ?? '').replaceAll('\n', ' ').trim();

  /// Kütüphane kartında ve masal başlığında kullanılacak kısa özet.
  String get title {
    final place = clean(mekan);
    return place.isNotEmpty ? '$place Macerası' : '${turkishGenitive(name)} Masalı';
  }
}

/// Türkçe tamlayan eki (-in/-ın/-un/-ün) ünlü uyumuna göre: "Elif'in", "Ela'nın",
/// "Uğur'un", "Ali'nin", "Gül'ün". (Eskiden her isme "'in" ekleniyordu.)
String turkishGenitive(String name) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return '';
  final last = trimmed.split(RegExp(r'\s+')).last;
  // Türkçe küçük harf: I → ı, İ → i (Dart'ın toLowerCase'i bunu yapmaz).
  final lower = last.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

  const vowels = 'aeıioöuüâîû';
  String? lastVowel;
  for (var i = lower.length - 1; i >= 0; i--) {
    if (vowels.contains(lower[i])) {
      lastVowel = lower[i];
      break;
    }
  }

  // İnce "l" ile biten birkaç yaygın ad: son ünlü "a" olsa da ek ince gelir
  // ("Kemal'ın" değil "Kemal'in").
  const softL = {'kemal', 'cemal', 'celal', 'hilal', 'bilal', 'nihal', 'helal'};
  if (softL.contains(lower)) lastVowel = 'e';

  final String suffix;
  switch (lastVowel) {
    case 'a':
    case 'ı':
    case 'â':
      suffix = 'ın';
    case 'o':
    case 'u':
    case 'û':
      suffix = 'un';
    case 'ö':
    case 'ü':
      suffix = 'ün';
    default: // e, i, î ve hiç ünlüsü olmayanlar
      suffix = 'in';
  }
  final endsWithVowel = vowels.contains(lower[lower.length - 1]);
  return "$trimmed'${endsWithVowel ? 'n' : ''}$suffix";
}
