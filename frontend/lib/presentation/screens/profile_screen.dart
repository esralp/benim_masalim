import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'splash_screen.dart'; // Yeni çocuk eklemek için
import 'loading_animation_screen.dart';
import 'global_state.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/magic_dialog.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/magic_snack.dart';
import '../widgets/routes.dart';
import 'saved_stories.dart';
import 'story_draft_store.dart';
import '../../services/achievement_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _totalStoriesCount = 0;
  // Başarım ilerlemesi ("Sadık Masalcı 2 / 3") için masal yaratılan farklı gün sayısı.
  int _storyDays = 0;

  @override
  void initState() {
    super.initState();
    _loadTotalStories();
  }

  Future<void> _loadTotalStories() async {
    // Profil değiştiğinde veya sayfa yüklendiğinde çocuğun sahip olduğu masal sayısını buluruz.
    final stories = await SavedStoriesStore.loadForChild(GlobalState.activeProfile.id);
    if (mounted) {
      setState(() {
        _totalStoriesCount = stories.length;
        _storyDays = AchievementService.distinctDays(stories.map((s) => s.createdAt));
      });
    }
  }

  /// Bir kategorinin kartları: kazanılanlar önde, kilitliler arkada. Her grup kendi içinde
  /// listedeki sırasını korur (kademeli başarımlar 1, 5, 7, 10... diye sıralı kalsın).
  List<Achievement> _categoryItems(AchievementCategory category) {
    final earned = GlobalState.activeProfile.achievements;
    final items = GlobalState.allAchievements.where((a) => a.category == category);
    return [...items.where((a) => earned.contains(a.id)), ...items.where((a) => !earned.contains(a.id))];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ─── ARKA PLAN ───
          Positioned.fill(
            child: Image.asset(
              'assets/images/arkaplan_iki_bulut.jpg',
              fit: BoxFit.cover,
            ),
          ),
          
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── ÜST BAR (Başlık ve Ayarlar) ───
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    child: Row(
                      children: [
                        _buildBackButton(context),
                        const SizedBox(width: 12),
                        Text(
                          'Profiller',
                          style: GoogleFonts.berkshireSwash(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF4A2B0F),
                            shadows: [
                              const Shadow(
                                color: Colors.black26,
                                blurRadius: 2.0,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ─── PROFİLLER (Yatay Liste) ───
                  const SizedBox(height: 8),
                  SizedBox(
                    // Avatar + altındaki ad. Ad büyük yazı ayarında uzar; liste yüksekliği de
                    // orantılı artmazsa avatarın altı taşıyordu (yazı ölçeği 1.0'da 110, aynı).
                    height: 110 + 24 * ((MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.7) - 1),
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        ...GlobalState.profiles.asMap().entries.map((entry) {
                          int idx = entry.key;
                          var profile = entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(right: 16),
                            child: _buildProfileAvatar(
                              name: profile.name,
                              isActive: idx == GlobalState.activeProfileIndex,
                              onTap: () {
                                setState(() {
                                  GlobalState.activeProfileIndex = idx;
                                });
                                GlobalState.saveProfiles();
                                _loadTotalStories();
                              },
                              onLongPress: () => _showProfileOptions(idx),
                            ),
                          );
                        }),
                        _buildAddChildButton(context),
                      ],
                    ),
                  ),

                  // Düzenleme ve silme yalnızca uzun basışla açıldığı için keşfedilmesi zordu: ipucu.
                  Padding(
                      padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                      child: Text(
                        'Düzenlemek ya da silmek için profilin üzerine uzun basın.',
                        style: GoogleFonts.berkshireSwash(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF8D6E63),
                        ),
                      ),
                    ),

                  const SizedBox(height: 24),

                  // ─── İSTATİSTİK KARTLARI (Toplam ve Okunan Masal) ───
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      children: [
                        _buildStatCard(
                          icon: Icons.menu_book_rounded,
                          iconColor: const Color(0xFF4FC3F7),
                          title: 'Toplam masal',
                          value: _totalStoriesCount.toString(),
                          valueColor: const Color(0xFF2CA3BA), // Tasarımdaki mavi sayı rengi
                        ),
                        const SizedBox(height: 16),
                        _buildStatCard(
                          icon: Icons.check_circle_rounded,
                          iconColor: const Color(0xFFFFB300),
                          // Aynı masalı yeniden okumak da sayılır (çocuklar sevdiği masalı tekrar ister); bu yüzden
                          // "okunan masal" değil "okuma sayısı": toplam masal sayısını geçebilir.
                          title: 'Okuma sayısı',
                          value: GlobalState.activeProfile.readCount.toString(),
                          valueColor: const Color(0xFFD89C00), // Tasarımdaki altın/hardal rengi
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ─── BAŞARIMLAR (Achievements) ───
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: _buildAchievementsSection(context),
                  ),

                  // Alt kısımdan boşluk
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return MagicIconButton.back(
      onTap: () {
        if (Navigator.canPop(context)) {
          Navigator.of(context).pop();
        } else {
          Navigator.of(context).pushReplacement(
            AppRoutes.fade(const LoadingAnimationScreen(), duration: const Duration(milliseconds: 500)),
          );
        }
      },
    );
  }



  Widget _buildProfileAvatar({required String name, required bool isActive, required VoidCallback onTap, required VoidCallback onLongPress}) {
    String firstLetter = name.isNotEmpty ? name[0].toUpperCase() : 'Ç';

    return BouncingButton(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? const Color(0xFFFFF3E0) : Colors.white,
            border: Border.all(
              color: isActive ? const Color(0xFFFF9800) : const Color(0xFFEAD1B6), 
              width: isActive ? 4 : 2,
            ),
            boxShadow: isActive ? [
              BoxShadow(color: const Color(0xFFFF9800).withValues(alpha: 0.4), blurRadius: 12, spreadRadius: 2)
            ] : [
              const BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
            ],
          ),
          child: Stack(
            children: [
              Center(
                child: Text(
                  firstLetter,
                  style: GoogleFonts.berkshireSwash(
                    fontSize: 36,
                    fontWeight: FontWeight.w600,
                    color: isActive ? const Color(0xFFD84315) : const Color(0xFF8D6E63),
                  ),
                ),
              ),
              if (isActive)
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    margin: const EdgeInsets.only(top: 2, right: 2),
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFD54F),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.star_rounded, color: Colors.white, size: 14),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          name,
          style: GoogleFonts.berkshireSwash(
            fontSize: 15,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            color: isActive ? const Color(0xFFD84315) : const Color(0xFF5D4037),
          ),
        ),
      ],
      ),
    );
  }

  Widget _buildAddChildButton(BuildContext context) {
    return BouncingButton(
      semanticLabel: 'Kahraman ekle',
      onTap: () async {
        // Kayıt formundan dönünce (yeni çocuk eklendiyse ya da vazgeçildiyse)
        // listeyi ve istatistikleri tazele; yoksa eklenen çocuk görünmüyordu.
        await Navigator.of(context).push(AppRoutes.fade(const SplashScreen()));
        if (!mounted) return;
        setState(() {});
        _loadTotalStories();
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.5),
              border: Border.all(color: const Color(0xFFEAD1B6), width: 2, style: BorderStyle.solid),
            ),
            child: const Center(
              child: Icon(Icons.add_rounded, size: 36, color: Color(0xFF8D6E63)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Kahraman Ekle',
            style: GoogleFonts.berkshireSwash(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF8D6E63),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({required IconData icon, required Color iconColor, required String title, required String value, required Color valueColor}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EE), // Parşömen tonu (Orijinaldeki krem rengi hap)
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEAD1B6), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15), // Açık arka plan
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 28),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.berkshireSwash(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF5D4037),
                ),
              ),
              Text(
                value,
                style: GoogleFonts.berkshireSwash(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: valueColor, 
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Başarılar: başlık ve toplam sayaç, ardından kategori kategori küçük kartlar.
  /// Her kategoride kazanılanlar başta durur (bkz. [_categoryItems]).
  Widget _buildAchievementsSection(BuildContext context) {
    final earned = GlobalState.activeProfile.achievements;
    final all = GlobalState.allAchievements;
    final unlockedCount = all.where((a) => earned.contains(a.id)).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Başarılar',
                style: GoogleFonts.berkshireSwash(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF4A2B0F),
                ),
              ),
            ),
            _buildAchievementCounter(unlockedCount, all.length),
          ],
        ),
        for (final category in AchievementCategory.values) ...[
          const SizedBox(height: 20),
          _buildSectionTitle(
            category.label,
            trailing:
                '${all.where((a) => a.category == category && earned.contains(a.id)).length}'
                ' / ${all.where((a) => a.category == category).length}',
          ),
          const SizedBox(height: 8),
          _buildAchievementGrid(context, _categoryItems(category)),
        ],
      ],
    );
  }

  Widget _buildSectionTitle(String title, {String? trailing}) {
    final style = GoogleFonts.berkshireSwash(fontSize: 18, fontWeight: FontWeight.w700, color: const Color(0xFF5D4037));
    return Row(
      children: [
        Expanded(child: Text(title, style: style)),
        if (trailing != null) Text(trailing, style: style.copyWith(fontSize: 14, color: const Color(0xFF8D6E63))),
      ],
    );
  }

  /// "Başarılar" başlığının yanındaki "3 / 30" hapı.
  Widget _buildAchievementCounter(int unlocked, int total) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EE),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAD1B6), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.emoji_events_rounded, size: 18, color: Color(0xFFD89C00)),
          const SizedBox(width: 4),
          Text(
            '$unlocked / $total',
            style: GoogleFonts.berkshireSwash(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: const Color(0xFF5D4037),
            ),
          ),
        ],
      ),
    );
  }

  ({int current, int target})? _progressOf(Achievement a) => AchievementService.progressFor(
    a.id,
    GlobalState.activeProfile,
    storyCount: _totalStoriesCount,
    distinctDays: _storyDays,
  );

  Widget _buildAchievementGrid(BuildContext context, List<Achievement> items) {
    final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 1.7);
    final earned = GlobalState.activeProfile.achievements;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: MediaQuery.sizeOf(context).width >= 600 ? 5 : 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        // İkon + iki satırlık ad + ilerleme çubuğu. Büyük yazı ayarında kart da
        // orantılı uzar; yoksa içerik taşardı.
        mainAxisExtent: 96 + 40 * textScale,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final a = items[i];
        return _buildAchievementCard(a, isUnlocked: earned.contains(a.id), progress: _progressOf(a));
      },
    );
  }

  Widget _buildAchievementCard(
    Achievement a, {
    required bool isUnlocked,
    required ({int current, int target})? progress,
  }) {
    final showProgress = !isUnlocked && progress != null;
    return BouncingButton(
      semanticLabel: '${a.title}, ${isUnlocked ? 'kazanıldı' : 'kazanılmadı'}',
      onTap: () => _showAchievementDetail(a, isUnlocked: isUnlocked, progress: progress),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
        decoration: BoxDecoration(
          color: isUnlocked ? const Color(0xFFFFF9EE) : const Color(0xFFFAF3E8),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: isUnlocked ? a.color.withValues(alpha: 0.5) : const Color(0xFFEAD1B6), width: 2),
          boxShadow: isUnlocked ? const [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))] : [],
        ),
        child: Column(
          children: [
            _buildAchievementIcon(a, isUnlocked: isUnlocked),
            const SizedBox(height: 6),
            Text(
              a.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.berkshireSwash(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                height: 1.15,
                color: isUnlocked ? const Color(0xFF5D4037) : const Color(0xFFA1887F),
              ),
            ),
            const Spacer(),
            if (showProgress) _buildProgress(progress),
          ],
        ),
      ),
    );
  }

  /// Renkli daire içinde ikon. Kilitliyse gri ve kilit işaretli.
  Widget _buildAchievementIcon(Achievement a, {required bool isUnlocked}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isUnlocked ? a.color : const Color(0xFFD7CCC8),
            shape: BoxShape.circle,
            boxShadow: isUnlocked
                ? [BoxShadow(color: a.color.withValues(alpha: 0.4), blurRadius: 6, offset: const Offset(0, 3))]
                : [],
          ),
          child: Icon(a.icon, color: isUnlocked ? Colors.white : Colors.white70, size: 26),
        ),
        if (!isUnlocked)
          Positioned(
            right: -4,
            top: -4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFF8D6E63),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFAF3E8), width: 2),
              ),
              child: const Icon(Icons.lock_rounded, color: Colors.white, size: 11),
            ),
          ),
      ],
    );
  }

  /// Kilitli kartın altındaki "7 / 10" çubuğu.
  Widget _buildProgress(({int current, int target}) p) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: p.current / p.target,
            minHeight: 5,
            backgroundColor: const Color(0xFFEAD1B6),
            valueColor: const AlwaysStoppedAnimation(Color(0xFFFFB300)),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '${p.current} / ${p.target}',
          style: GoogleFonts.berkshireSwash(fontSize: 11, fontWeight: FontWeight.w700, color: const Color(0xFF8D6E63)),
        ),
      ],
    );
  }

  /// Karta dokununca: başarımın açıklaması ve durumu.
  void _showAchievementDetail(
    Achievement a, {
    required bool isUnlocked,
    required ({int current, int target})? progress,
  }) {
    final status = isUnlocked
        ? 'Bu başarımı kazandınız! 🎉'
        : progress != null
        ? 'Şu ana kadar: ${progress.current} / ${progress.target}'
        : 'Henüz kazanılmadı. Masal yarattıkça açılır.';
    showDialog<void>(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: a.icon,
        iconColor: isUnlocked ? a.color : const Color(0xFFA1887F),
        title: a.title,
        message: '${a.description}\n\n$status',
        actions: [MagicDialogAction('Tamam', () => Navigator.of(ctx).pop(), kind: MagicActionKind.primary)],
      ),
    );
  }

  /// Uzun basınca: Düzenle / Sil / Vazgeç. Tek profil varken silme seçeneği gösterilmez
  /// (uygulamada en az bir profil kalmalı).
  void _showProfileOptions(int index) {
    final profile = GlobalState.profiles[index];
    final canDelete = GlobalState.profiles.length > 1;
    showDialog<void>(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: Icons.face_rounded,
        title: profile.name,
        message: canDelete
            ? 'Bu profille ne yapmak istersiniz?'
            : 'Bu profili düzenleyebilirsiniz. En az bir profil kalması gerektiği için silinemez.',
        actions: [
          MagicDialogAction(
            'Düzenle',
            () {
              Navigator.of(ctx).pop();
              _editProfile(profile);
            },
            kind: MagicActionKind.primary,
          ),
          if (canDelete)
            MagicDialogAction(
              'Sil',
              () {
                Navigator.of(ctx).pop();
                _showDeleteDialog(index, profile.name);
              },
              kind: MagicActionKind.danger,
            ),
          MagicDialogAction('Vazgeç', () => Navigator.of(ctx).pop(), kind: MagicActionKind.link),
        ],
      ),
    );
  }

  /// Kahraman formunu bu profilin bilgileriyle açar; kaydedilirse listeyi tazeler.
  Future<void> _editProfile(ChildProfile profile) async {
    final messenger = ScaffoldMessenger.of(context);
    final changed = await Navigator.of(context).push<bool>(AppRoutes.fade(SplashScreen(editing: profile)));
    if (!mounted) return;
    setState(() {});
    if (changed == true) showMagicSnack(messenger, 'Profil güncellendi ✨');
  }

  void _showDeleteDialog(int index, String name) {
    if (GlobalState.profiles.length <= 1) {
      showMagicSnack(ScaffoldMessenger.of(context), 'En az 1 profil bulunmalıdır! Silinemez 🌟');
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: Icons.delete_outline_rounded,
        iconColor: const Color(0xFFD9534F),
        title: 'Profili Sil',
        message: '$name isimli profili ve tüm masallarını silmek istediğinize emin misiniz? Bu işlem geri alınamaz.',
        actions: [
          MagicDialogAction('İptal', () => Navigator.of(ctx).pop()),
          MagicDialogAction(
            'Sil',
            () async {
              Navigator.of(ctx).pop();
              final removedId = GlobalState.profiles[index].id;
              setState(() {
                GlobalState.profiles.removeAt(index);
                if (GlobalState.activeProfileIndex == index) {
                  GlobalState.activeProfileIndex = 0;
                } else if (GlobalState.activeProfileIndex > index) {
                  GlobalState.activeProfileIndex -= 1;
                }
              });
              // Önce profili kalıcı olarak kaldır, sonra masallarını ve
              // resimlerini sil.
              await GlobalState.saveProfiles();
              await SavedStoriesStore.deleteForChild(removedId);
              unawaited(StoryDraftStore.clearForChild(removedId));
              // Aktif çocuk değişmiş olabilir: "Toplam masal" kartı
              // silinen çocuğun sayısını göstermeye devam etmesin.
              if (mounted) _loadTotalStories();
            },
            kind: MagicActionKind.danger,
          ),
        ],
      ),
    );
  }
}
