import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/achievement_service.dart';
import '../../services/flutter_story_service.dart';
import '../../services/story_illustrator.dart';
import '../../services/story_pdf_export.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/magic_snack.dart';
import '../widgets/routes.dart';
import '../widgets/sign_button.dart';
import '../widgets/story_cover.dart';
import '../widgets/story_pdf_flow.dart';
import 'library_screen.dart';
import 'loading_animation_screen.dart';
import 'saved_stories.dart';
import 'story_draft_store.dart';
import 'story_request.dart';

class StorySaveScreen extends StatefulWidget {
  final StoryRequest request;
  final List<Map<String, dynamic>> pages;
  /// Resimleri hâlâ gelen masalda resim sırası.
  final StoryIllustration? illustration;
  final ImageNotice imageNotice;

  const StorySaveScreen({
    super.key,
    required this.request,
    required this.pages,
    this.illustration,
    this.imageNotice = ImageNotice.none,
  });

  @override
  State<StorySaveScreen> createState() => _StorySaveScreenState();
}

class _StorySaveScreenState extends State<StorySaveScreen> {
  bool _saving = false;

  /// PDF hazırlanıp kaydedilirken diğer düğmeler beklenir (masal bu sırada silinmesin).
  bool _exporting = false;

  bool get _busy => _saving || _exporting;

  @override
  void initState() {
    super.initState();
    // Resimler bu ekrandayken de gelebilir: PDF düğmesi resimler bitince kendiliğinden açılır.
    widget.illustration?.addListener(_onIllustration);
  }

  @override
  void dispose() {
    widget.illustration?.removeListener(_onIllustration);
    super.dispose();
  }

  void _onIllustration() {
    if (mounted) setState(() {});
  }

  /// Sayfanın o an bilinen resim dosyası: bu ekran açıkken gelen resim de sayılır.
  String _imageOf(Map<String, dynamic> page) =>
      StoryPdfFlow.imageOf(widget.illustration, page['page'] as int, page['imagePath'] as String);

  /// Masalı KAYDETMEDEN ana sayfaya döner. Masal kaybolacağı için indirilen
  /// resimleri de siler (yoksa diskte sahipsiz kalıyorlardı).
  Future<void> _discardAndGoHome() async {
    if (_busy) return;
    setState(() => _saving = true); // Art arda basılmasın.
    unawaited(StoryDraftStore.clear());
    unawaited(IllustrationService.discard(widget.illustration));
    await StoryImages.deleteAll(widget.pages.map((p) => p['imagePath'] as String));
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      AppRoutes.fade(const LoadingAnimationScreen()),
      (route) => false,
    );
  }

  Future<void> _saveAndGoToLibrary() async {
    if (_busy) return;
    setState(() => _saving = true);

    // Bu ekran açıkken de resim gelebilir: en güncel dosyalar yazılır; kalanlar sonradan eklenir.
    final illustration = widget.illustration;
    final story = SavedStory(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      childId: widget.request.childId,
      childName: widget.request.name,
      title: widget.request.title,
      pages: widget.pages
          .map((p) => SavedStoryPage(
                page: p['page'] as int,
                text: p['text'] as String,
                imagePath: _imageOf(p),
              ))
          .toList(),
      createdAt: DateTime.now(),
      imageJob: illustration == null || illustration.isFinished ? null : illustration.job,
      imageNotice: illustration?.notice ?? widget.imageNotice,
    );

    // 1) Masalı kaydet. Burası başarısız olursa kullanıcıya hata göster, tekrar denesin.
    try {
      await SavedStoriesStore.save(story);
    } catch (e) {
      // Teknik hata metni (dosya yolu vb.) çocuğa gösterilmez, yalnızca konsola yazılır.
      debugPrint('Masal kaydedilemedi: $e');
      if (!mounted) return;
      setState(() => _saving = false);
      showMagicSnack(
        ScaffoldMessenger.of(context),
        'Masal kaydedilemedi. Telefonda boş yer olduğundan emin olup tekrar dene.',
      );
      return;
    }

    // Masal kütüphanede: taslağa gerek kalmadı (resimler kütüphanenin).
    unawaited(StoryDraftStore.clear());
    // Kayıt sürerken gelen resim varsa kütüphanedeki masala da işlenir.
    if (illustration != null) unawaited(illustration.sync());

    // 2) Başarımlar. Masal ARTIK KAYITLI; başarım hesabında bir sorun çıkarsa
    // kullanıcıya "kaydedilemedi" deyip aynı masalı ikinci kez kaydettirmeyelim.
    var unlocked = <String>[];
    try {
      final childStories = await SavedStoriesStore.loadForChild(widget.request.childId);
      unlocked = await AchievementService.awardForSavedStory(
        request: widget.request,
        childStories: childStories,
      );
    } catch (e) {
      debugPrint('Başarım hesabı başarısız (masal kaydedildi): $e');
    }

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => LibraryScreen(achievementIdsToShow: unlocked)),
      (route) => false,
    );
  }

  // ─── PDF olarak indir ───

  bool get _imagesPending => StoryPdfFlow.imagesPending(widget.illustration);

  String get _pdfLabel {
    if (_exporting) return 'PDF hazırlanıyor...';
    if (_imagesPending) return 'Resimler çiziliyor...';
    return 'PDF Olarak İndir';
  }

  Future<void> _downloadPdf() async {
    if (_busy) return;
    await StoryPdfFlow.download(
      context,
      title: widget.request.title,
      illustration: widget.illustration,
      pages: () => [
        for (final p in widget.pages) (text: p['text'] as String, imagePath: _imageOf(p)),
      ],
      onBusy: (busy) {
        if (mounted) setState(() => _exporting = busy);
      },
      savedHint: 'Masalı uygulamada da saklamak istersen "Masalı Kaydet"e bas.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;
    // Kapak, kısa ekranlarda küçülür (eskiden her ekranda ekran genişliğinin %70'iydi
    // ve 320x568 gibi ekranlarda içerik taşıyordu).
    final coverSide = math.min(w * 0.70, math.max(140.0, h * 0.30));
    // Buton genişliği: telefonda ekranın %84'ü; tablette içerik 9:16 genişliğini aşmaz (ana menüdeki gibi).
    final buttonWidth = math.min(w, h * 0.5625) * 0.84;
    // Resimsiz masalda (imagePath boş) kapak alanında kitap simgeli yer tutucu görünür.
    final cover = widget.pages.isNotEmpty
        ? StoryImages.provider(widget.pages.first['imagePath'] as String)
        : null;

    // Kayıt sürerken geri tuşu/kaydırma ile ekrandan çıkılamaz. Aksi halde masal
    // kaydedilmiş olduğu hâlde kullanıcı okuma ekranına döner, "bitir"e basıp
    // aynı masalı ikinci kez kaydedebilirdi.
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
      body: Stack(
        children: [
          // Arka Plan (Bulutlu arkaplan)
          Positioned.fill(
            child: Image.asset(
              'assets/images/arkaplan_iki_bulut.jpg',
              fit: BoxFit.cover,
            ),
          ),

          // Kapatma Butonu -> kaydetmeden Ana Sayfa'ya dön
          Positioned(
            top: 40,
            left: 16,
            child: BouncingButton(
              semanticLabel: 'Kaydetmeden çık',
              onTap: _busy ? () {} : _discardAndGoHome,
              child: const Padding(
                padding: EdgeInsets.all(12.0),
                child: Icon(Icons.close, size: 32, color: Color(0xFF5C3A16)),
              ),
            ),
          ),

          // Ana İçerik
          SafeArea(
            // Küçük ekran ya da büyük yazı ayarında içerik sığmazsa kaydırılabilir;
            // sığıyorsa eskisi gibi ortalanır.
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Tüm içeriği yukarı taşımak için üstteki boşluğu sildik ve alta boşluk ekleyeceğiz
                  Text(
                    "Masalın Sonu!",
                    style: GoogleFonts.cinzel(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF5C3A16),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Bu harika macerayı kaydetmek ister misin?",
                    style: GoogleFonts.ebGaramond(
                      fontSize: 18,
                      color: const Color(0xFF5C3A16),
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  SizedBox(height: math.min(40.0, h * 0.04)),

                  // Kapak Resmi
                  SizedBox(
                    width: coverSide,
                    height: coverSide,
                    child: StoryCoverFrame(
                      image: cover,
                      borderRadius: 24,
                      borderWidth: 4,
                      placeholderIconSize: 72,
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 12,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: math.min(28.0, h * 0.035)),

                  // Ahşap tabela butonlar (ana menüdekilerle aynı). Eskiden saydam kenar boşluğu çok
                  // olan küçük bir görsel kullanılıyordu; tahta, kutusunun yarısından azını kaplıyordu.
                  SizedBox(
                    width: buttonWidth,
                    child: Column(
                      children: [
                        SignButton(
                          asset: 'assets/images/buton_ahsap_yeni.webp',
                          label: _saving ? 'Kaydediliyor...' : 'Masalı Kaydet',
                          textColor: const Color(0xFFFFF0D0),
                          shadowColor: const Color(0xCC3A2208),
                          textLeftFraction: 0.22,
                          onTap: _busy ? () {} : _saveAndGoToLibrary,
                        ),
                        SizedBox(height: math.min(18.0, h * 0.022)),
                        // PDF yalnızca burada, masalın sonunda indirilir (paylaşma yok, yalnızca kaydetme).
                        if (StoryPdfExporter.isSupported) ...[
                          Opacity(
                            // Resimler beklenirken ya da PDF hazırlanırken soluk: basınca nedenini söyler.
                            opacity: _exporting || _imagesPending ? 0.65 : 1,
                            child: SignButton(
                              asset: 'assets/images/buton_gumus_yeni.webp',
                              label: _pdfLabel,
                              textColor: const Color(0xFF3E4A55),
                              shadowColor: const Color(0x88FFFFFF),
                              textLeftFraction: 0.22,
                              onTap: _busy ? () {} : _downloadPdf,
                            ),
                          ),
                          SizedBox(height: math.min(18.0, h * 0.022)),
                        ],
                        SignButton(
                          asset: 'assets/images/buton_koyu_yeni.webp',
                          label: 'Kaydetme',
                          textColor: const Color(0xFFF5D9A8),
                          shadowColor: const Color(0xCC241202),
                          textLeftFraction: 0.22,
                          onTap: _busy ? () {} : _discardAndGoHome,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
