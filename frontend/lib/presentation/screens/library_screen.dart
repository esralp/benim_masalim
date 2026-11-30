import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/flutter_story_service.dart';
import '../../services/story_illustrator.dart';
import '../../services/story_pdf_export.dart';
import 'global_state.dart';
import 'loading_animation_screen.dart';
import 'saved_stories.dart';
import 'story_reading_screen.dart';
import 'story_request.dart';

import '../widgets/achievement_overlay.dart';
import '../widgets/magic_dialog.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/routes.dart';
import '../widgets/story_cover.dart';
import '../widgets/story_pdf_flow.dart';

class LibraryScreen extends StatefulWidget {
  /// Masal kaydedildikten sonra gelindiyse, o masalla yeni kazanılan başarımlar
  /// (kazanılma sırasıyla). Hepsi sırayla gösterilir.
  final List<String> achievementIdsToShow;

  const LibraryScreen({
    super.key,
    this.achievementIdsToShow = const [],
  });

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  // Fotoğrafın altındaki isim (en çok 2 satır) ve tarih alanı için sabit yükseklik
  static const double _captionHeight = 60;

  late Future<List<SavedStory>> _storiesFuture;

  /// PDF hazırlanırken ekran beklenir (üstte "PDF hazırlanıyor..." görünür).
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _storiesFuture = SavedStoriesStore.loadForChild(GlobalState.activeProfile.id);

    if (widget.achievementIdsToShow.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showAchievements());
    }
  }

  /// Yeni kazanılan başarımları sırayla, üst üste binmeden gösterir.
  Future<void> _showAchievements() async {
    for (final id in widget.achievementIdsToShow) {
      if (!mounted) return;
      final matches = GlobalState.allAchievements.where((a) => a.id == id);
      if (matches.isEmpty) continue;
      await showAchievementOverlay(context, matches.first);
    }
  }

  void _reload() {
    setState(() {
      _storiesFuture = SavedStoriesStore.loadForChild(GlobalState.activeProfile.id);
    });
  }

  Future<void> _openStory(SavedStory story) async {
    final owner = GlobalState.profileFor(story.childId);
    // Resimleri henüz tamamlanmamışsa gelmeye devam eder; okurken sayfada belirir.
    final job = story.imageJob;
    final illustration = job == null
        ? null
        : IllustrationService.obtain(job: job, pageImages: story.pageImages, notice: story.imageNotice);
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StoryReadingScreen(
          imageNotice: story.imageNotice,
          illustration: illustration,
          isSavedStory: true,
          savedTitle: story.title,
          request: StoryRequest(
            childId: story.childId,
            name: story.childName,
            age: owner.age,
            gender: owner.gender,
          ),
          pages: story.pages
              .map((p) => {'page': p.page, 'text': p.text, 'imagePath': p.imagePath})
              .toList(),
        ),
      ),
    );
    // Okurken gelen resimler kapakta da görünsün.
    if (mounted) _reload();
  }

  /// Masal kaydedildikten sonra kütüphaneye "pushAndRemoveUntil" ile
  /// geliniyor, yani arkada dönülecek sayfa yok. O durumda pop() siyah
  /// ekran açıyordu; artık geri dönülecek sayfa yoksa ana sayfaya gidiyoruz.
  void _goBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(AppRoutes.fade(const LoadingAnimationScreen()));
  }

  /// Uzun basınca: PDF Olarak İndir / Sil / Vazgeç (profiller ekranındaki gibi).
  /// PDF yalnızca Android'de olduğu için başka platformda doğrudan silme sorulur.
  void _showStoryOptions(SavedStory story) {
    if (_exporting) return;
    if (!StoryPdfExporter.isSupported) {
      _confirmDelete(story);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: Icons.menu_book_rounded,
        title: story.title,
        message: 'Bu masalla ne yapmak istersin?',
        actions: [
          MagicDialogAction(
            'PDF Olarak İndir',
            () {
              Navigator.of(ctx).pop();
              _downloadPdf(story);
            },
            kind: MagicActionKind.primary,
          ),
          MagicDialogAction(
            'Sil',
            () {
              Navigator.of(ctx).pop();
              _confirmDelete(story);
            },
            kind: MagicActionKind.danger,
          ),
          MagicDialogAction('Vazgeç', () => Navigator.of(ctx).pop(), kind: MagicActionKind.link),
        ],
      ),
    );
  }

  Future<void> _downloadPdf(SavedStory story) async {
    // Resimleri henüz tamamlanmamış masal: resimler gelmeye devam etsin; PDF onları bekler.
    final job = story.imageJob;
    final illustration = job == null
        ? null
        : IllustrationService.obtain(job: job, pageImages: story.pageImages, notice: story.imageNotice);
    if (StoryPdfFlow.imagesPending(illustration)) unawaited(illustration!.start());

    await StoryPdfFlow.download(
      context,
      title: story.title,
      illustration: illustration,
      pages: () => [
        for (final p in story.pages)
          (text: p.text, imagePath: StoryPdfFlow.imageOf(illustration, p.page, p.imagePath)),
      ],
      onBusy: (busy) {
        if (mounted) setState(() => _exporting = busy);
      },
    );
  }

  Future<void> _confirmDelete(SavedStory story) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => MagicDialog(
        icon: Icons.delete_outline_rounded,
        iconColor: const Color(0xFFD9534F),
        title: 'Masalı sil',
        message: '"${story.title}" kütüphaneden silinsin mi? Bu işlem geri alınamaz.',
        actions: [
          MagicDialogAction('Vazgeç', () => Navigator.of(ctx).pop(false)),
          MagicDialogAction('Sil', () => Navigator.of(ctx).pop(true), kind: MagicActionKind.danger),
        ],
      ),
    );
    if (confirmed != true) return;

    await SavedStoriesStore.delete(story.id);
    if (!mounted) return;
    _reload();
  }

  /// "18.11.2026" biçiminde kısa tarih. Aynı başlıklı masalları ayırt etmeye yarar.
  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  Widget _buildStoryCard(SavedStory story) {
    final cover = StoryImages.provider(story.coverImagePath);
    return Semantics(
      button: true,
      label: '${story.title}, ${_formatDate(story.createdAt)}. $_longPressAction için uzun bas.',
      child: GestureDetector(
        onTap: () => _openStory(story),
        onLongPress: () => _showStoryOptions(story), // Uzun basınca: PDF / Sil
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Fotoğraflar her zaman kare (resim yoksa kitap simgeli yer tutucu)
            AspectRatio(
              aspectRatio: 1,
              child: StoryCoverFrame(image: cover),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: _captionHeight,
              child: Column(
                // Yukarıdan dizilir: tarih, başlığın hemen altında durur. (Eskiden başlık kalan
                // yüksekliğin tamamını kaplıyor ve tarih en alta itiliyordu; tek satırlık
                // başlıklarda ikisinin arası çok açılıyordu.)
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      story.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.berkshireSwash(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFF5C3A16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _formatDate(story.createdAt),
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 11,
                      color: const Color(0xFF8D6E63),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBanner(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Stack(
      alignment: Alignment.center,
      children: [
        // ─── GÖLGE KATMANI ───
        Transform.translate(
          offset: const Offset(0, 9),
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 11.0, sigmaY: 11.0),
            child: Image.asset(
              'assets/images/masal_resim_1.webp',
              width: w * 0.78,
              fit: BoxFit.contain,
              color: const Color(0x8C5C3A14),
              colorBlendMode: BlendMode.srcIn,
            ),
          ),
        ),
        // ─── GERÇEK PLAKA RESMİ ───
        Image.asset(
          'assets/images/masal_resim_1.webp',
          width: w * 0.78,
          fit: BoxFit.contain,
        ),
        Text(
          'Kütüphanem',
          style: GoogleFonts.berkshireSwash(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF4A2B0F),
            shadows: [
              const Shadow(
                color: Colors.black26,
                blurRadius: 3.0,
                offset: Offset(0, 2),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Uzun basınca yapılabilenler (ipucu ve ekran okuyucu için).
  String get _longPressAction => StoryPdfExporter.isSupported ? 'PDF olarak indirmek ya da silmek' : 'Silmek';

  /// PDF indirme ve silme yalnızca uzun basışla açıldığı için keşfedilemiyordu: listenin üstünde
  /// küçük bir ipucu gösterir.
  Widget _withHint(Widget grid) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
          child: Text(
            StoryPdfExporter.isSupported
                ? 'PDF olarak indirmek ya da silmek için masalın üzerine uzun bas.'
                : 'Bir masalı silmek için üzerine uzun bas.',
            textAlign: TextAlign.center,
            style: GoogleFonts.berkshireSwash(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF6D4C41),
            ),
          ),
        ),
        Expanded(child: grid),
      ],
    );
  }

  Widget _buildMessage(String text, {Widget? action}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: GoogleFonts.berkshireSwash(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF5C3A16),
              ),
            ),
            if (action != null) ...[const SizedBox(height: 16), action],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Grid hücresinin oranını, fotoğraf tam kare kalacak şekilde ekran genişliğine göre hesaplıyoruz
    const gridHorizontalPadding = 24.0;
    const gridCrossSpacing = 16.0;
    final screenWidth = MediaQuery.of(context).size.width;
    final cellWidth = (screenWidth - gridHorizontalPadding * 2 - gridCrossSpacing) / 2;
    final cardAspectRatio = cellWidth / (cellWidth + 6 + _captionHeight);

    // Android'in sistem geri tuşu da aynı _goBack mantığını kullansın.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        // PDF hazırlanırken ekrandan çıkılmaz (kaydetme penceresi birazdan açılacak).
        if (!didPop && !_exporting) _goBack();
      },
      child: Scaffold(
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
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  _buildBanner(context),
                  Expanded(
                    child: FutureBuilder<List<SavedStory>>(
                      future: _storiesFuture,
                      builder: (context, snapshot) {
                        if (snapshot.connectionState != ConnectionState.done) {
                          return const Center(child: CircularProgressIndicator());
                        }
                        // Okuma başarısız olduysa "masalın yok" DEME: kullanıcı
                        // masallarının silindiğini sanıp telaşlanır.
                        if (snapshot.hasError) {
                          return _buildMessage(
                            'Masallar şu an yüklenemedi.',
                            action: ElevatedButton(onPressed: _reload, child: const Text('Tekrar dene')),
                          );
                        }
                        final stories = snapshot.data ?? [];
                        if (stories.isEmpty) {
                          return _buildMessage(
                            'Henüz kaydedilmiş bir masalın yok.\nBir macera yarat, burada saklayalım!',
                          );
                        }
                        return _withHint(GridView.builder(
                          padding: const EdgeInsets.fromLTRB(
                              gridHorizontalPadding, 16, gridHorizontalPadding, 24),
                          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2, // Her satırda en fazla 2 masal
                            mainAxisSpacing: 20,
                            crossAxisSpacing: gridCrossSpacing,
                            childAspectRatio: cardAspectRatio,
                          ),
                          itemCount: stories.length,
                          itemBuilder: (context, index) {
                            return _buildStoryCard(stories[index]);
                          },
                        ));
                      },
                    ),
                  ),
                ],
              ),
            ),

            // ─── GERİ BUTONU ───
            Positioned(
              top: 12,
              left: 0, // "Kütüphanem" plakasına değmesin diye sola yaslı
              child: SafeArea(
                child: MagicIconButton.back(onTap: _goBack),
              ),
            ),

            // ─── PDF HAZIRLANIYOR ───
            // Birkaç saniye sürebilir; bu sırada başka masala basılmasın, geri çıkılmasın.
            if (_exporting) ...[
              const ModalBarrier(dismissible: false, color: Color(0x66000000)),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E7),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: const Color(0xFFD9B45C), width: 3),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Color(0xFF5C3A16)),
                      const SizedBox(height: 16),
                      Text(
                        'PDF hazırlanıyor...',
                        style: GoogleFonts.fredoka(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF5C3A16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
