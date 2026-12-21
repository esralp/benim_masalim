import '../presentation/screens/global_state.dart';
import '../presentation/screens/saved_stories.dart';
import '../presentation/screens/story_request.dart';

/// Başarımların kuralları.
///
/// Kurallar eskiden masal kaydetme ekranının içine gömülüydü ve aynı anda
/// birden çok başarım açılırsa yalnızca biri gösteriliyordu. Artık yeni
/// kazanılanların HEPSİ, kazanılma sırasıyla döner; ekran sırayla gösterir.
///
/// - Masal KAYDEDİLİNCE: [awardForSavedStory] (sayı, çeşitlilik, zaman, macera başarımları)
/// - Masal SONUNA KADAR OKUNUNCA: [awardForRead] ("Kitap Kurdu", "Okuma Şampiyonu")
class AchievementService {
  AchievementService._();

  /// "Seri Yazar": çocuğun en yeni 3 masalı birbirinden en fazla [maxGap]
  /// arayla yaratılmış mı? (Eskiden "oturum sayacı" idi: uygulama kapanınca
  /// sıfırlanıyor ve tüm çocukları birlikte sayıyordu.)
  static bool hasSerialStreak(Iterable<DateTime> createdAt, {Duration maxGap = const Duration(hours: 2)}) {
    final times = createdAt.toList()..sort((a, b) => b.compareTo(a)); // en yeni başta
    if (times.length < 3) return false;
    return times[0].difference(times[1]) <= maxGap && times[1].difference(times[2]) <= maxGap;
  }

  /// Masal yaratılan farklı gün sayısı ("Sadık Masalcı", "Masal Haftası").
  static int distinctDays(Iterable<DateTime> createdAt) =>
      createdAt.map((t) => DateTime(t.year, t.month, t.day)).toSet().length;

  /// Sayılabilen başarımlar için ilerleme: şu anki değer ve hedef (ör. 7 / 10 masal).
  /// Zamana ya da tek bir seçime bağlı başarımlarda ("Gece Kuşu", "Uzay Yolcusu")
  /// ilerleme yoktur, null döner.
  ///
  /// Kazanma kuralları da bu tabloyu kullanır; profilde görünen hedefle
  /// gerçek kural birbirinden kopmasın diye.
  static ({int current, int target})? progressFor(
    String id,
    ChildProfile profile, {
    int storyCount = 0,
    int distinctDays = 0,
  }) {
    final (current, target) = switch (id) {
      'first_story' => (storyCount, 1),
      'hero_growing' => (storyCount, 5),
      'collector' => (storyCount, 7),
      'story_explorer' => (storyCount, 10),
      'story_treasure' => (storyCount, 20),
      'legend_teller' => (storyCount, 40),
      'story_wizard' => (storyCount, 60),
      'hundred_stories' => (storyCount, 100),
      'first_read' => (profile.readCount, 1),
      'bookworm' => (profile.readCount, 5),
      'reading_champion' => (profile.readCount, 15),
      'reading_master' => (profile.readCount, 30),
      'reading_legend' => (profile.readCount, 50),
      'concept_master' => (profile.usedThemes.length, 5),
      'world_traveler' => (profile.usedPlaces.length, 5),
      'weather_wizard' => (profile.usedSeasons.length, 4),
      'emotion_explorer' => (profile.usedTones.length, 4),
      'friend_collector' => (profile.usedFriends.length, 5),
      'wise_heart' => (profile.usedLessons.length, 5),
      // Her adımda raf 9 seçenek sunar; "hepsini dene" kademesi.
      'all_themes' => (profile.usedThemes.length, 9),
      'all_places' => (profile.usedPlaces.length, 9),
      'all_tones' => (profile.usedTones.length, 9),
      'all_seasons' => (profile.usedSeasons.length, 9),
      'all_friends' => (profile.usedFriends.length, 9),
      'all_lessons' => (profile.usedLessons.length, 9),
      'loyal_teller' => (distinctDays, 3),
      'story_week' => (distinctDays, 7),
      'story_fan' => (distinctDays, 14),
      'story_month' => (distinctDays, 30),
      _ => (-1, -1),
    };
    if (target < 0) return null;
    return (current: current.clamp(0, target), target: target);
  }

  /// [list]'e [value]'yu (boş değilse ve yoksa) ekler; eklendiyse true.
  static bool _track(List<String> list, String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty || list.contains(v)) return false;
    list.add(v);
    return true;
  }

  /// [childStories], yeni kaydedilen masal DAHİL, çocuğun tüm masallarıdır.
  /// Yeni kazanılan başarım kimliklerini, kazanılma sırasıyla döner.
  static Future<List<String>> awardForSavedStory({
    required StoryRequest request,
    required List<SavedStory> childStories,
    DateTime? now,
  }) async {
    final profile = GlobalState.profileFor(request.childId);
    final time = now ?? DateTime.now();
    final unlocked = <String>[];

    // Çeşitlilik takibi ("Konsept Ustası", "Dünya Gezgini", "Duygu Gezgini"...).
    var changed = _track(profile.usedThemes, request.tema ?? 'Bilinmeyen');
    changed |= _track(profile.usedPlaces, request.mekan);
    changed |= _track(profile.usedTones, request.ton);
    changed |= _track(profile.usedSeasons, request.mevsim);
    changed |= _track(profile.usedFriends, request.dostKarakter);
    changed |= _track(profile.usedLessons, request.ders);
    if (changed) await GlobalState.saveProfiles();

    Future<void> check(bool condition, String id) async {
      if (condition && await GlobalState.unlockAchievement(id, profileId: profile.id)) {
        unlocked.add(id);
      }
    }

    final storiesToday = childStories
        .where((s) =>
            s.createdAt.year == time.year && s.createdAt.month == time.month && s.createdAt.day == time.day)
        .length;
    final count = childStories.length;
    final days = distinctDays(childStories.map((s) => s.createdAt));

    /// İlerleme tablosundaki hedefe ulaşıldıysa kazandırır.
    Future<void> checkGoal(String id) {
      final p = progressFor(id, profile, storyCount: count, distinctDays: days)!;
      return check(p.current >= p.target, id);
    }

    await check(true, 'first_story');
    await check(hasSerialStreak(childStories.map((s) => s.createdAt)), 'serial_writer');
    await checkGoal('concept_master');
    await check(time.hour >= 20 || time.hour < 6, 'night_owl'); // Akşam 8'den sabah 6'ya
    await check(request.ton == 'Sakin', 'sweet_dreams');
    await check(request.usedCustomInput, 'detail_hunter');
    await checkGoal('collector');
    await checkGoal('hero_growing');
    await check(storiesToday >= 2, 'story_time'); // Aynı gün içinde 2 masal

    // Kitaplık büyüdükçe
    await checkGoal('story_explorer');
    await checkGoal('story_treasure');
    await checkGoal('legend_teller');
    await checkGoal('story_wizard');
    await checkGoal('hundred_stories');
    // Çeşitlilik
    await checkGoal('world_traveler');
    await checkGoal('weather_wizard');
    await checkGoal('emotion_explorer');
    await checkGoal('friend_collector');
    await checkGoal('wise_heart');
    for (final id in ['all_themes', 'all_places', 'all_tones', 'all_seasons', 'all_friends', 'all_lessons']) {
      await checkGoal(id);
    }
    // Zaman
    await check(time.hour >= 6 && time.hour < 10, 'early_bird'); // Sabah 6-10
    await check(time.weekday == DateTime.saturday || time.weekday == DateTime.sunday, 'weekend_fun');
    await checkGoal('loyal_teller');
    await checkGoal('story_week');
    await checkGoal('story_fan');
    await checkGoal('story_month');
    // Maceralar
    await check(request.tema == 'Ejderha' || request.gorev == 'Ejderhayla Dost Ol', 'dragon_friend');
    await check(request.tema == 'Uzay', 'space_traveler');
    await check(request.tema == 'Sualtı' || request.mekan == 'Issız Ada', 'sea_explorer');
    await check(request.tema == 'Şato' || request.mekan == 'Büyük Şato', 'palace_guest');
    await check(request.tema == 'Zaman', 'time_traveler');
    await check(request.gorev == 'Hazine Bul', 'treasure_hunter');
    await check(request.gorev == 'Barış Yap', 'peace_maker');

    return unlocked;
  }

  /// Bir masal sonuna kadar okununca (okuma sayısı artırıldıktan SONRA) çağrılır.
  /// Yeni kazanılan başarım kimliklerini döner.
  static Future<List<String>> awardForRead(String? childId) async {
    final profile = GlobalState.profileFor(childId);
    final unlocked = <String>[];
    for (final id in ['first_read', 'bookworm', 'reading_champion', 'reading_master', 'reading_legend']) {
      final p = progressFor(id, profile)!;
      if (p.current >= p.target && await GlobalState.unlockAchievement(id, profileId: profile.id)) {
        unlocked.add(id);
      }
    }
    return unlocked;
  }
}
