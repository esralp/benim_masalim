import 'dart:io';
import 'package:flutter/material.dart';
import '../../utils/sound_helper.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui';
import '../widgets/bouncing_button.dart';
import 'global_state.dart';
import 'loading_animation_screen.dart'; // Ana sayfaya dönmek için
import 'story_request.dart';
import 'story_save_screen.dart'; // Masalı kaydetme ekranı

class StoryReadingScreen extends StatefulWidget {
  final StoryRequest request;
  // Her sayfa {'page': int, 'text': String, 'imagePath': String} şeklinde.
  final List<Map<String, dynamic>> pages;
  // true ise: Kütüphane'den açılmış, zaten kaydedilmiş bir masal okunuyor demektir
  // (sonunda tekrar "Kaydet mi?" sorulmaz, sadece geri dönülür).
  final bool isSavedStory;

  const StoryReadingScreen({
    super.key,
    required this.request,
    required this.pages,
    this.isSavedStory = false,
  });

  @override
  State<StoryReadingScreen> createState() => _StoryReadingScreenState();
}

class _StoryReadingScreenState extends State<StoryReadingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < widget.pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  void _goHome() {
    // Splash/tanışma ekranına DEĞİL, doğrudan Ana Sayfa'ya (aktif profille) dön.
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

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final w = MediaQuery.of(context).size.width;

    return Scaffold(
      body: Stack(
        children: [
          // Arka Plan (Rengarenk olmayan, sade ve temiz arka plan)
          Positioned.fill(
            child: Image.asset(
              'assets/images/arkaplan.jpg',
              fit: BoxFit.cover,
            ),
          ),

          // Geri Dönüş ve Kapatma
          // TODO: Şimdilik yorum satırına alındı (kanka isteği üzerine).
          // Positioned(
          //   top: 40,
          //   left: 16,
          //   child: IconButton(
          //     icon: const Icon(Icons.close, size: 32, color: Color(0xFF5C3A16)),
          //     onPressed: () {
          //       if (widget.isSavedStory) {
          //         // Kütüphaneden açılmıştı, sadece oraya geri dön.
          //         Navigator.of(context).pop();
          //       } else {
          //         // Yeni üretilen bir masaldan kaydetmeden çıkılıyor -> Ana Sayfa.
          //         _goHome();
          //       }
          //     },
          //   ),
          // ),

          // Sayfa İçeriği (PageView)
          Positioned(
            top: 0, // Üst boşluk artık sayfaya göre _buildStoryPage içinde ayarlanıyor
            bottom: 0,
            left: 0,
            right: 0,
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) {
                SoundHelper.playPageFlipSound();
                  setState(() {
                  _currentPage = index;
                });
              },
              itemCount: widget.pages.length,
              itemBuilder: (context, index) {
                return _buildStoryPage(widget.pages[index], w, h, index == 0);
              },
            ),
          ),

          // Alt Gezinme Butonları ve Sayfa Göstergesi
          Positioned(
            bottom: 30,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Geri Butonu
                Opacity(
                  opacity: _currentPage > 0 ? 1.0 : 0.0,
                  child: BouncingButton(
                    onTap: _currentPage > 0 ? _prevPage : () {},
                    child: const Padding(
                      padding: EdgeInsets.all(8.0),
                      child: Icon(Icons.arrow_back_ios_new, color: Color(0xFF5C3A16), size: 28),
                    ),
                  ),
                ),

                // Sayfa Göstergesi (Sade metin)
                Container(
                  alignment: Alignment.center,
                  child: Text(
                    'Sayfa ${_currentPage + 1} / ${widget.pages.length}',
                    style: GoogleFonts.fredoka(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF4A2B0F), // Koyu kahverengi
                    ),
                  ),
                ),

                // İleri Butonu veya Bitiş Butonu
                _currentPage < widget.pages.length - 1
                    ? BouncingButton(
                        onTap: _nextPage,
                        child: const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: Icon(Icons.arrow_forward_ios, color: Color(0xFF5C3A16), size: 28),
                        ),
                      )
                    : BouncingButton(
                        onTap: () {
                          if (widget.isSavedStory) {
                            // Zaten kaydedilmiş bir masal, tekrar kaydetme sorulmaz.
                            Navigator.of(context).pop();
                            return;
                          }
                          // Bitiş Aksiyonu -> Kaydetme Ekranına Geç
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => StorySaveScreen(
                                request: widget.request,
                                pages: widget.pages,
                              ),
                            ),
                          );
                        },
                        child: const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: Icon(Icons.check, color: Color(0xFF5C3A16), size: 28),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoryPage(Map<String, dynamic> pageData, double w, double h, bool isFirstPage) {
    final imagePath = pageData['imagePath'] as String;
    final text = pageData['text'] as String;

    return Column(
      children: [
        // Üst boşluk: 1. sayfada, soldaki çarpı butonuyla (top: 40) aynı
        // hizada dursun diye aynı değer kullanıldı.
        SizedBox(height: isFirstPage ? 40 : h * 0.08),

        // Başlık Alanı (Sadece ilk sayfada görünür)
        if (isFirstPage)
          Container(
            margin: const EdgeInsets.only(top: 0, bottom: 8),
            width: w * 0.72, // Başlık ve fotoğrafı yukarı/derli topluya almak için küçültüldü
            child: Stack(
              alignment: Alignment.center,
              children: [
                // ─── GÖLGE KATMANI ───
                Transform.translate(
                  offset: const Offset(4, 6), // Gölge sağa ve aşağı düşsün
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0), // Yumuşak gölge
                    child: Image.asset(
                      'assets/images/masal_resim_1.png',
                      width: w * 0.72,
                      fit: BoxFit.contain,
                      color: Colors.black.withOpacity(0.3), // Yarı saydam siyah
                    ),
                  ),
                ),
                // ─── GERÇEK RESİM ───
                Image.asset(
                  'assets/images/masal_resim_1.png',
                  width: w * 0.72,
                  fit: BoxFit.contain,
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 4), // Süslemeden dolayı hafif aşağı ittik
                  child: Text(
                    widget.request.title,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.fredoka(
                      fontSize: 20, // Başlık büyük ve okunaklı
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF5C3A16), // Koyu kahverengi
                      shadows: [
                        const Shadow(color: Colors.white70, blurRadius: 4, offset: Offset(1, 1))
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Resim Alanı (Üstte)
        Container(
          width: w * 0.72,
          height: w * 0.72,
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF8EE), // Resim yüklenene kadar görünen renk
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFD9B45C), width: 4),
            image: DecorationImage(
              image: FileImage(File(imagePath)),
              fit: BoxFit.cover,
            ),
            boxShadow: const [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
        ),

        // Metin Alanı - Parşömen (Altta Tam Genişlik ve Tabana Oturmuş)
        Expanded(
          child: Container(
            width: w, // Ekranın tam genişliğini kaplasın
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/parsomen_yirtik.webp'),
                fit: BoxFit.fill, // Kenarlara tam otursun
                // Diğer sayfalardaki aydınlık altın/bej tonuyla aynı olması için filtre eklendi
                colorFilter: ColorFilter.mode(Color(0x3DFFD98A), BlendMode.srcATop),
              ),
            ),
            // Yazılar uzun olursa diye kaydırılabilir alan
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              // Butonların üstünü örtmemesi için bottom padding'i 100 verdik
              padding: const EdgeInsets.only(left: 14, right: 14, bottom: 100, top: 40),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(
                  fontSize: 19,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                  color: const Color(0xFF3E2723),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
