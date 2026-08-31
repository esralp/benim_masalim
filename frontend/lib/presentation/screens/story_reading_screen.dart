import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:ui';
import 'dart:math' as math;
import '../widgets/bouncing_button.dart';
import '../../utils/sound_helper.dart';
import 'splash_screen.dart'; // Anasayfaya dönmek için
import 'story_save_screen.dart'; // Masalı kaydetme ekranı

class StoryReadingScreen extends StatefulWidget {
  const StoryReadingScreen({super.key});

  @override
  State<StoryReadingScreen> createState() => _StoryReadingScreenState();
}

class _StoryReadingScreenState extends State<StoryReadingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  // Örnek masal verisi (4 sayfa)
  final List<Map<String, String>> _storyPages = [
    {
      'image': 'assets/images/space_adventure.jpg', // Harika bir resim
      'text': 'Bir varmış bir yokmuş, uzak diyarlarda küçük bir çocuk yaşarmış. Bu çocuk maceralara atılmayı çok severmiş. Bir gün ormanda yürürken tuhaf bir kapı bulmuş...'
    },
    {
      'image': 'assets/images/time_travel.jpg',
      'text': 'Kapıdan içeri adım attığında, her şeyin devasa olduğu büyülü bir ormanla karşılaşmış. Ağaçların yaprakları altın gibi parlıyor, gökyüzünde mor bulutlar yüzüyormuş.'
    },
    {
      'image': 'assets/images/space_adventure.jpg',
      'text': 'Ormanın derinliklerinde bilge bir baykuşla tanışmış. Baykuş ona, "Gerçek cesaret korkmamak değil, korktuğun halde ilerleyebilmektir" demiş ve ona sihirli bir yıldız tozu vermiş.'
    },
    {
      'image': 'assets/images/time_travel.jpg',
      'text': 'Yıldız tozunu havaya savuran çocuk, anında evine geri dönmüş. Yaşadığı bu macera ona çok şey öğretmiş. O günden sonra her zorlukta bilge baykuşun sözünü hatırlamış.'
    },
  ];

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _storyPages.length - 1) {
      SoundHelper.playPageFlipSound();
      _pageController.nextPage(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      SoundHelper.playPageFlipSound();
      _pageController.previousPage(
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOutCubic,
      );
    }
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
          Positioned(
            top: 16,
            left: 0,
            child: SafeArea(
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.chevron_left, color: Colors.black, size: 34),
                onPressed: () {
                  // Her şeyi sıfırlayıp ana menüye dön
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (context) => const SplashScreen()),
                    (Route<dynamic> route) => false,
                  );
                },
              ),
            ),
          ),

          // Sayfa İçeriği (PageView)
          Positioned(
            top: h * 0.08, // Daha yukarıdan başlasın ki başlık yukarı çıksın
            bottom: 0,     
            left: 0,       
            right: 0,
            child: NotificationListener<ScrollStartNotification>(
              onNotification: (notification) {
                if (notification.metrics.axis == Axis.horizontal) {
                  SoundHelper.playPageFlipSound();
                }
                return false;
              },
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                },
                itemCount: _storyPages.length,
                itemBuilder: (context, index) {
                  return AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, child) {
                      double value = 1.0;
                      if (_pageController.position.haveDimensions) {
                        value = _pageController.page! - index;
                      } else {
                        value = (_currentPage - index).toDouble();
                      }
                      
                      // Kullanıcının özellikle istediği DIŞA DOĞRU açılma efekti (Ekrana çarpma hissiyatı)
                      final double rotationY = (value * math.pi / 2).clamp(-math.pi / 2, math.pi / 2);
                      
                      final double opacity = (1 - value.abs()).clamp(0.0, 1.0);

                      return Transform(
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.001) // 3D perspektifi orijinal güçlü haline geri getirdik
                          ..rotateY(rotationY),
                        alignment: value <= 0 ? FractionalOffset.centerRight : FractionalOffset.centerLeft,
                        child: Opacity(
                          opacity: opacity,
                          child: child,
                        ),
                      );
                    },
                    child: _buildStoryPage(_storyPages[index], w, h, index == 0),
                  );
                },
              ),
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
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF5C3A16),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))
                        ],
                      ),
                      child: const Icon(Icons.arrow_back_ios_new, color: Colors.white),
                    ),
                  ),
                ),

                // Sayfa Göstergesi (Sade metin)
                Container(
                  alignment: Alignment.center,
                  child: Text(
                    'Sayfa ${_currentPage + 1} / ${_storyPages.length}',
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 20, 
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF4A2B0F), // Koyu kahverengi
                    ),
                  ),
                ),

                // İleri Butonu veya Bitiş Butonu
                _currentPage < _storyPages.length - 1
                    ? BouncingButton(
                        onTap: _nextPage,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF5C3A16),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))
                            ],
                          ),
                          child: const Icon(Icons.arrow_forward_ios, color: Colors.white),
                        ),
                      )
                    : BouncingButton(
                        onTap: () {
                          // Bitiş Aksiyonu -> Kaydetme Ekranına Geç
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (context) => const StorySaveScreen()),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFF5C3A16), // Arayüzle uyumlu kahverengi bitiş butonu
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: const [
                              BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2))
                            ],
                          ),
                          child: const Icon(Icons.check, color: Colors.white),
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStoryPage(Map<String, String> pageData, double w, double h, bool isFirstPage) {
    return Column(
      children: [
        // Başlık Alanı (Sadece ilk sayfada görünür)
        if (isFirstPage)
          Container(
            margin: const EdgeInsets.only(top: 0, bottom: 20),
            width: w * 0.90, // Başlığı iyice büyüttük (hem genişler hem uzar)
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
                      width: w * 0.90,
                      fit: BoxFit.contain,
                      color: Colors.black.withOpacity(0.3), // Yarı saydam siyah
                    ),
                  ),
                ),
                // ─── GERÇEK RESİM ───
                Image.asset(
                  'assets/images/masal_resim_1.png',
                  width: w * 0.90,
                  fit: BoxFit.contain,
                ),
                if (pageData.containsKey('title'))
                  Padding(
                    padding: const EdgeInsets.only(top: 4), // Süslemeden dolayı hafif aşağı ittik
                    child: Text(
                      pageData['title']!,
                      style: GoogleFonts.berkshireSwash(
                        fontSize: 24, // Başlık büyük ve okunaklı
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
          )
        else
          // Diğer sayfalarda başlık olmadığı için resmin çok yukarı fırlamasını engelleyecek küçük bir boşluk
          SizedBox(height: h * 0.06),

        
        // Resim Alanı (Üstte)
        Container(
          width: w * 0.70,
          height: w * 0.70,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFFDF8EE), // Resim yüklenene kadar görünen renk
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFD9B45C), width: 4),
            image: DecorationImage(
              image: AssetImage(pageData['image']!),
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
              padding: const EdgeInsets.only(left: 48, right: 48, bottom: 100, top: 40), 
              child: Text(
                pageData['text']!,
                textAlign: TextAlign.center,
                style: GoogleFonts.berkshireSwash(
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
