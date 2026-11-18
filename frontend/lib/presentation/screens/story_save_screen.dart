import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/achievement_service.dart';
import '../../services/flutter_story_service.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/routes.dart';
import '../widgets/story_cover.dart';
import 'library_screen.dart';
import 'loading_animation_screen.dart';
import 'saved_stories.dart';
import 'story_request.dart';

class StorySaveScreen extends StatefulWidget {
  final StoryRequest request;
  final List<Map<String, dynamic>> pages;

  const StorySaveScreen({
    super.key,
    required this.request,
    required this.pages,
  });

  @override
  State<StorySaveScreen> createState() => _StorySaveScreenState();
}

class _StorySaveScreenState extends State<StorySaveScreen> {
  bool _saving = false;

  /// Masalı KAYDETMEDEN ana sayfaya döner. Masal kaybolacağı için indirilen
  /// resimleri de siler (yoksa diskte sahipsiz kalıyorlardı).
  Future<void> _discardAndGoHome() async {
    if (_saving) return;
    setState(() => _saving = true); // Art arda basılmasın.
    await StoryImages.deleteAll(widget.pages.map((p) => p['imagePath'] as String));
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      AppRoutes.fade(const LoadingAnimationScreen()),
      (route) => false,
    );
  }

  Future<void> _saveAndGoToLibrary() async {
    if (_saving) return;
    setState(() => _saving = true);

    final story = SavedStory(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      childId: widget.request.childId,
      childName: widget.request.name,
      title: widget.request.title,
      pages: widget.pages
          .map((p) => SavedStoryPage(
                page: p['page'] as int,
                text: p['text'] as String,
                imagePath: p['imagePath'] as String,
              ))
          .toList(),
      createdAt: DateTime.now(),
    );

    // 1) Masalı kaydet. Burası başarısız olursa kullanıcıya hata göster, tekrar denesin.
    try {
      await SavedStoriesStore.save(story);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaydederken bir hata oluştu: $e')),
      );
      return;
    }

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

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final h = MediaQuery.of(context).size.height;
    // Kapak, kısa ekranlarda küçülür (eskiden her ekranda ekran genişliğinin %70'iydi
    // ve 320x568 gibi ekranlarda içerik taşıyordu).
    final coverSide = math.min(w * 0.70, math.max(140.0, h * 0.30));
    // Resimsiz masalda (imagePath boş) kapak alanında kitap simgeli yer tutucu görünür.
    final cover = widget.pages.isNotEmpty
        ? StoryImages.provider(widget.pages.first['imagePath'] as String)
        : null;

    // Kayıt sürerken geri tuşu/kaydırma ile ekrandan çıkılamaz. Aksi halde masal
    // kaydedilmiş olduğu hâlde kullanıcı okuma ekranına döner, "bitir"e basıp
    // aynı masalı ikinci kez kaydedebilirdi.
    return PopScope(
      canPop: !_saving,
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
              onTap: _saving ? () {} : _discardAndGoHome,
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

                  const SizedBox(height: 10),

                  Column(
                    children: [
                      // Kaydet Butonu
                      Transform.translate(
                        offset: const Offset(0, -10), // Resme yakınlık
                        child: BouncingButton(
                          onTap: _saving ? () {} : _saveAndGoToLibrary,
                          child: _buildWoodButton(
                            _saving ? 'Kaydediliyor...' : 'Masalı Kaydet',
                            w * 0.95, // Genişliği biraz daha artırdık
                          ),
                        ),
                      ),
                      // Kaydetme Butonu
                      Transform.translate(
                        offset: const Offset(0, -55), // Butonlar arası mesafeyi ayarladık
                        child: BouncingButton(
                          onTap: _saving ? () {} : _discardAndGoHome,
                          child: _buildWoodButton('Kaydetme', w * 0.95), // Genişliği artırdık
                        ),
                      ),
                    ],
                  ),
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

  Widget _buildWoodButton(String text, double width) {
    final height = width / 3.4; // Oranı değiştirdik: Buton artık boyuna (yukarıdan aşağıya) çok daha ince olacak
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          // GÖLGE KATMANI
          Transform.translate(
            offset: const Offset(4, 6),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
              child: Image.asset(
                'assets/images/buton_kendi_tema.webp',
                width: width,
                height: height,
                fit: BoxFit.fill,
                color: Colors.black.withValues(alpha: 0.4),
              ),
            ),
          ),
          // GERÇEK BUTON RESMİ
          Image.asset(
            'assets/images/buton_kendi_tema.webp',
            width: width,
            height: height,
            fit: BoxFit.fill,
          ),
          // İKON VE YAZI
          Align(
            alignment: Alignment.center,
            child: Transform.translate(
              offset: const Offset(-6, 3), // Sağa kaydırmak yerine sola kaydırıyoruz
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    text,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 22, // Yazı boyutunu hafif küçülttük, taşmayı tamamen önlüyor
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF4A2B0F),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
