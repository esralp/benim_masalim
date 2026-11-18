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
    return place.isNotEmpty ? '$place Macerası' : "$name'in Masalı";
  }
}
