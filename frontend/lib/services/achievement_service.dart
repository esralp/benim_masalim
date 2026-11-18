import '../presentation/screens/global_state.dart';
import '../presentation/screens/saved_stories.dart';
import '../presentation/screens/story_request.dart';

/// Bir masal kaydedildiğinde hangi başarımların kazanıldığını hesaplar.
///
/// Kurallar eskiden masal kaydetme ekranının içine gömülüydü ve aynı anda
/// birden çok başarım açılırsa yalnızca biri gösteriliyordu. Artık yeni
/// kazanılanların HEPSİ, kazanılma sırasıyla döner; ekran sırayla gösterir.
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

    // Tema takibi ("Konsept Ustası" için).
    final theme = request.tema ?? 'Bilinmeyen';
    if (!profile.usedThemes.contains(theme)) {
      profile.usedThemes.add(theme);
      await GlobalState.saveProfiles();
    }

    Future<void> check(bool condition, String id) async {
      if (condition && await GlobalState.unlockAchievement(id, profileId: profile.id)) {
        unlocked.add(id);
      }
    }

    final storiesToday = childStories
        .where((s) =>
            s.createdAt.year == time.year && s.createdAt.month == time.month && s.createdAt.day == time.day)
        .length;

    await check(true, 'first_story');
    await check(hasSerialStreak(childStories.map((s) => s.createdAt)), 'serial_writer');
    await check(profile.usedThemes.length >= 5, 'concept_master');
    await check(time.hour >= 20 || time.hour < 6, 'night_owl'); // Akşam 8'den sabah 6'ya
    await check(request.ton == 'Sakin', 'sweet_dreams');
    await check(request.usedCustomInput, 'detail_hunter');
    await check(childStories.length >= 7, 'collector');
    await check(childStories.length >= 5, 'hero_growing');
    await check(storiesToday >= 2, 'story_time'); // Aynı gün içinde 2 masal

    return unlocked;
  }
}
