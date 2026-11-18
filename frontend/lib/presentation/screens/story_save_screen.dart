import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/flutter_story_service.dart';
import '../widgets/bouncing_button.dart';
import 'global_state.dart';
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

  void _goHome() {
    final active = GlobalState.activeProfile;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (context) => LoadingAnimationScreen(
          name: active.name,
          age: active.age,
          gender: active.gender,
        ),
      ),
      (route) => false,
    );
  }

  Future<void> _saveAndGoToLibrary() async {
    if (_saving) return;
    setState(() => _saving = true);

    try {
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

      await SavedStoriesStore.save(story);
    
    // Oturum (peş peşe) masal sayacını artır
    GlobalState.sessionStoryCount++;

    // Tema takibi
    final themeName = widget.request.tema ?? 'Bilinmeyen';
    if (!GlobalState.activeProfile.usedThemes.contains(themeName)) {
      GlobalState.activeProfile.usedThemes.add(themeName);
      await GlobalState.saveProfiles();
    }

    // Başarım kontrolleri
    final isFirstStoryUnlocked = await GlobalState.unlockAchievement('first_story');
    
    bool isSerialWriterUnlocked = false;
    if (GlobalState.sessionStoryCount >= 3) {
      isSerialWriterUnlocked = await GlobalState.unlockAchievement('serial_writer');
    }

    bool isConceptMasterUnlocked = false;
    if (GlobalState.activeProfile.usedThemes.length >= 5) {
      isConceptMasterUnlocked = await GlobalState.unlockAchievement('concept_master');
    }

    bool isNightOwlUnlocked = false;
    final nowHour = DateTime.now().hour;
    if (nowHour >= 20 || nowHour < 6) { // Akşam 8'den sabah 6'ya kadar
      isNightOwlUnlocked = await GlobalState.unlockAchievement('night_owl');
    }

    bool isSweetDreamsUnlocked = false;
    if (widget.request.ton == 'Sakin') {
      isSweetDreamsUnlocked = await GlobalState.unlockAchievement('sweet_dreams');
    }

    bool isDetailHunterUnlocked = false;
    if (widget.request.usedCustomInput) {
      isDetailHunterUnlocked = await GlobalState.unlockAchievement('detail_hunter');
    }
    
    // YENİ BAŞARIMLAR İÇİN KONTROLLER
    final childStories = await SavedStoriesStore.loadForChild(widget.request.childId);
    final totalStoriesCount = childStories.length;
    
    bool isCollectorUnlocked = false;
    if (totalStoriesCount >= 7) { // 7. masalda koleksiyonculuk başlıyor
      isCollectorUnlocked = await GlobalState.unlockAchievement('collector');
    }

    bool isHeroGrowingUnlocked = false;
    if (totalStoriesCount >= 5) {
      isHeroGrowingUnlocked = await GlobalState.unlockAchievement('hero_growing');
    }

    bool isStoryTimeUnlocked = false;
    final now = DateTime.now();
    final storiesToday = childStories.where((s) => s.createdAt.year == now.year && s.createdAt.month == now.month && s.createdAt.day == now.day).length;
    if (storiesToday >= 2) { // Aynı gün içinde 2 masal yaratıldı
      isStoryTimeUnlocked = await GlobalState.unlockAchievement('story_time');
    }

    // Hangi başarımı göstereceğimizi seçiyoruz (aynı anda birden fazla olursa en son çıkanı önceliklendiriyoruz)
    final achievementToShow = isStoryTimeUnlocked
        ? 'story_time'
        : (isHeroGrowingUnlocked
            ? 'hero_growing'
            : (isCollectorUnlocked
                ? 'collector'
                : (isDetailHunterUnlocked
                    ? 'detail_hunter'
                    : (isSweetDreamsUnlocked
                        ? 'sweet_dreams'
                        : (isNightOwlUnlocked
                            ? 'night_owl'
                            : (isConceptMasterUnlocked 
                                ? 'concept_master' 
                                : (isSerialWriterUnlocked ? 'serial_writer' : (isFirstStoryUnlocked ? 'first_story' : null))))))));

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => LibraryScreen(
            showAchievementOverlay: achievementToShow != null,
            achievementIdToShow: achievementToShow,
          ),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaydederken bir hata oluştu: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    // Resimsiz masalda (imagePath boş) kapak alanı sadece çerçeve olarak görünür.
    final cover = widget.pages.isNotEmpty
        ? StoryImages.provider(widget.pages.first['imagePath'] as String)
        : null;

    return Scaffold(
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
              onTap: _saving ? () {} : _goHome,
              child: const Padding(
                padding: EdgeInsets.all(12.0),
                child: Icon(Icons.close, size: 32, color: Color(0xFF5C3A16)),
              ),
            ),
          ),

          // Ana İçerik
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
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
                  const SizedBox(height: 40),

                  // Kapak Resmi
                  Container(
                    width: w * 0.70,
                    height: w * 0.70,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDF8EE),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFD9B45C), width: 4),
                      image: cover != null ? DecorationImage(image: cover, fit: BoxFit.cover) : null,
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
                          onTap: _saving ? () {} : _goHome,
                          child: _buildWoodButton('Kaydetme', w * 0.95), // Genişliği artırdık
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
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
                color: Colors.black.withOpacity(0.4),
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
