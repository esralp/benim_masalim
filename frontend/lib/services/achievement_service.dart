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

    await check(true, 'first_story');
    await check(hasSerialStreak(childStories.map((s) => s.createdAt)), 'serial_writer');
    await check(profile.usedThemes.length >= 5, 'concept_master');
    await check(time.hour >= 20 || time.hour < 6, 'night_owl'); // Akşam 8'den sabah 6'ya
    await check(request.ton == 'Sakin', 'sweet_dreams');
    await check(request.usedCustomInput, 'detail_hunter');
    await check(count >= 7, 'collector');
    await check(count >= 5, 'hero_growing');
    await check(storiesToday >= 2, 'story_time'); // Aynı gün içinde 2 masal

    // Kitaplık büyüdükçe
    await check(count >= 10, 'story_explorer');
    await check(count >= 20, 'story_treasure');
    await check(count >= 40, 'legend_teller');
    // Çeşitlilik
    await check(profile.usedPlaces.length >= 5, 'world_traveler');
    await check(profile.usedSeasons.length >= 4, 'weather_wizard');
    await check(profile.usedTones.length >= 4, 'emotion_explorer');
    await check(profile.usedFriends.length >= 5, 'friend_collector');
    await check(profile.usedLessons.length >= 5, 'wise_heart');
    // Zaman
    await check(time.hour >= 6 && time.hour < 10, 'early_bird'); // Sabah 6-10
    await check(time.weekday == DateTime.saturday || time.weekday == DateTime.sunday, 'weekend_fun');
    await check(days >= 3, 'loyal_teller');
    await check(days >= 7, 'story_week');
    // Maceralar
    await check(request.tema == 'Ejderha' || request.gorev == 'Ejderhayı Yen', 'dragon_friend');
    await check(request.tema == 'Uzay', 'space_traveler');

    return unlocked;
  }

  /// Bir masal sonuna kadar okununca (okuma sayısı artırıldıktan SONRA) çağrılır.
  /// Yeni kazanılan başarım kimliklerini döner.
  static Future<List<String>> awardForRead(String? childId) async {
    final profile = GlobalState.profileFor(childId);
    final unlocked = <String>[];
    for (final (threshold, id) in [(5, 'bookworm'), (15, 'reading_champion')]) {
      if (profile.readCount >= threshold && await GlobalState.unlockAchievement(id, profileId: profile.id)) {
        unlocked.add(id);
      }
    }
    return unlocked;
  }
}
