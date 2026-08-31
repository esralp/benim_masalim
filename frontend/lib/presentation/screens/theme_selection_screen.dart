import 'dart:ui'; // ImageFilter için eklendi
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/parchment_banner.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/magic_trail_overlay.dart';
import 'location_selection_screen.dart'; // YENİ EKLENDİ
import 'package:flutter/services.dart';

class ThemeSelectionScreen extends StatefulWidget {
  final String name;
  final int age;
  final String gender;

  const ThemeSelectionScreen({
    super.key,
    required this.name,
    required this.age,
    required this.gender,
  });

  @override
  State<ThemeSelectionScreen> createState() => _ThemeSelectionScreenState();
}

class _ThemeSelectionScreenState extends State<ThemeSelectionScreen> {
  final List<Map<String, String>> _themes = [
    {'name': 'Orman', 'image': 'assets/images/magical_forest.jpg'},
    {'name': 'Uzay', 'image': 'assets/images/space_adventure.jpg'},
    {'name': 'Zaman', 'image': 'assets/images/time_travel.jpg'},
    {'emoji': '🧜‍♀️', 'name': 'Sualtı', 'color': '0xFF64B5F6'},
    {'emoji': '🏰', 'name': 'Şato', 'color': '0xFFBA68C8'},
    {'emoji': '🌷', 'name': 'Bahçe', 'color': '0xFFF06292'},
    {'emoji': '🐉', 'name': 'Ejderha', 'color': '0xFFFF8A65'},
    {'emoji': '🗼', 'name': 'Kule', 'color': '0xFF4DB6AC'},
    {'emoji': '🦉', 'name': 'Hayvanlar', 'color': '0xFFFFD54F'},
  ];

  String? _droppedTheme;
  bool _isGlobalDragging = false; // Kullanıcının şu an bir temayı sürükleyip sürüklemediğini takip eder

  Widget _buildProgressIndicator(int totalSteps, int currentStep) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16, left: 60, right: 60),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(totalSteps, (index) {
          bool isActive = index == currentStep;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            margin: const EdgeInsets.symmetric(horizontal: 6),
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isActive 
                  ? const Color(0xFF4A2B0F) 
                  : const Color(0xFF4A2B0F).withValues(alpha: 0.1),
              shape: BoxShape.circle,
              border: isActive 
                  ? null
                  : Border.all(color: const Color(0xFF4A2B0F).withValues(alpha: 0.3), width: 1.5),
            ),
            child: Text(
              '${index + 1}',
              style: GoogleFonts.berkshireSwash(
                color: isActive ? Colors.white : const Color(0xFF4A2B0F).withValues(alpha: 0.6),
                fontSize: 16,
                fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          );
        }),
      ),
      ),
    );
  }

  Widget _buildThemeItem(Map<String, String> theme) {
    // Sadece Çerçeve, Tabela ve Yazı (110x110 sabit raf kutusu üzerine oturtulur)
    Widget itemWidget = (_droppedTheme != null && theme['name'] != null && _droppedTheme == theme['name']) ? const SizedBox(width: 110, height: 110) : SizedBox(
      width: 110, // Rafın FractionalOffset değerlerini bozmamak için zorunlu 110!
      height: 110, 
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 1. DIŞ ÇERÇEVE VE İÇ RESİM GRUBU
          Positioned(
            top: -40,    // Yukarı taşır
            bottom: -30, // Aşağı taşır
            left: -30,   // Sola taşır
            right: -30,  // Sağa taşır
            child: Stack(
              alignment: Alignment.center, 
              children: [
                // 1.1 İÇERİK RESMİ (Orman resmi vb.)
                if (theme.containsKey('image'))
                  Positioned(
                    top: 55,    // Resmin boyutunu hafif büyüttük deliği doldursun diye
                    bottom: 55, 
                    left: 50,   
                    right: 50,  
                    child: ClipOval(
                      child: Transform.scale(
                        scale: 1.5, // GİZLİ SİLAH: Resmin içindeki beyaz sınırı kırpıp dışarı atar!
                        child: Image.asset(
                          theme['image']!,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  
                // 1.2 Dış Çerçeve
                Image.asset(
                  'assets/images/gecis_efekti_on.png',
                  width: 170, 
                  height: 180,
                  fit: BoxFit.fill, 
                  filterQuality: FilterQuality.high,
                ),
              ],
            ),
          ),
          
          // 2. ALT TABELA VE YAZI GRUBU
          Positioned(
            bottom: -115, 
            left: -100,   
            right: -100,  
            child: Stack(
              alignment: Alignment.center,
              children: [
                // 2.1 Arka Plan Tabela Resmi
                Image.asset(
                  'assets/images/gecis_efekti_arka.png',
                  height: 280, 
                  fit: BoxFit.contain,
                ),
                
                // 2.2 Tabelanın İçindeki Yazı
                if (theme.containsKey('image'))
                  Positioned(
                    top: 135,
                    left: 95,  // Kağıdın düz alanına %100 hapsetmek için çok daha daraltıldı
                    right: 95, 
                    child: FittedBox(
                      fit: BoxFit.scaleDown, 
                      child: Text(
                        theme['name']!,
                        textAlign: TextAlign.center,
                        maxLines: 1, 
                        style: GoogleFonts.berkshireSwash(
                          fontSize: 12, // Font boyutu ufaltıldı
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF4A2B0F), 
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );


    return Draggable<Map<String, String>>(
      data: theme,
      onDragStarted: () {
        setState(() {
          _isGlobalDragging = true;
        });
      },
      onDragEnd: (details) {
        setState(() {
          _isGlobalDragging = false;
        });
      },
      onDraggableCanceled: (velocity, offset) {
        setState(() {
          _isGlobalDragging = false;
        });
      },
      feedback: Material(
        color: Colors.transparent, 
        child: Transform.scale(
          scale: 1.1, 
          child: itemWidget,
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.4, 
        child: itemWidget,
      ),
      child: GestureDetector(
        onTap: () async {
          setState(() {
            _droppedTheme = theme['name'];
          });
          print("${theme['name']} seçildi!");

          // Geçiş yapmadan önce 1 saniye bekle
          await Future.delayed(const Duration(milliseconds: 750));
          if (!mounted) return;
          Navigator.push(
                                context,
                                PageRouteBuilder(
                                  pageBuilder: (context, animation, secondaryAnimation) => LocationSelectionScreen(
                                    name: widget.name,
                                    age: widget.age,
                                    gender: widget.gender,
                                  ),
                                  transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                    const begin = Offset(1.0, 0.0);
                                    const end = Offset.zero;
                                    var curve = Curves.easeInOut;
                                    var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                                    return SlideTransition(
                                      position: animation.drive(tween),
                                      child: child,
                                    );
                                  },
                                  transitionDuration: const Duration(seconds: 1),
                                ),
                              ).then((_) {
                                if (mounted) {
                                  setState(() {
                                    _droppedTheme = null;
                                  });
                                }
                              });
        },
        child: itemWidget,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Scaffold(
      backgroundColor: const Color(0xFFFDEBAF), // Beyazlık sırıtmasın diye arka planla uyumlu renk
      body: MagicTrailOverlay( 
        enabled: _isGlobalDragging, // SADECE BİR ŞEY SÜRÜKLENİRKEN AKTİF OLUR
        child: SizedBox.expand( 
          child: Stack(children: [
          // ─── ARKA PLAN RESMİ ───
          Positioned.fill(
            child: Image.asset(
              'assets/images/arkaplan.jpg',
              fit: BoxFit.cover,
            ),
          ),

          SafeArea(
            child: Stack(
              children: [
                SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(), // Sayfanın kaymasını engellemek için eklendi
                  child: Column(
                    children: [
                      // ─── BAŞLIK (PARŞÖMEN) ───
                    const SizedBox(height: 10), // Ekranın en üstünden çok az boşluk
                    _buildProgressIndicator(7, 0), // 7 sayfa var, 1. sayfadayız (index 0)
                    const ParchmentBanner(
                      title: 'Temanı Seç!',
                      subtitle: 'Hadi, ayıcığın sihirli kazanına\nbir tema fırlat!',
                    ),
                
                // Banner ile raf arasına boşluk ekleyerek ayıcık ve kitaplığı aşağı ittik
                const SizedBox(height: 70), 

                // ─── RAF + AYICIK STACK (Sayfanın üst kısmında kalacak) ───
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. Raf (Arka plan) -> Artık Stack'in boyutunu kısıtlamadan kendi boyutunu belirliyor!
                    Padding(
                      padding: const EdgeInsets.only(top: 85), // Ayıcık hit-test alanı için 155 aşağı itildi
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5), // Rafı sağdan soldan hafif boşluklu bırak
                        child: Stack(
                          children: [
                            // ─── GÖLGE KATMANI ───
                            Transform.translate(
                              offset: const Offset(6, 12), // Gölge sağa ve aşağı düşsün
                              child: ImageFiltered(
                                imageFilter: ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0), // Yumuşak gölge
                                child: Image.asset(
                                  'assets/images/tema_kutusu.png',
                                  fit: BoxFit.contain,
                                  color: Colors.black.withOpacity(0.4), // Yarı saydam siyah
                                  filterQuality: FilterQuality.high, // Yüksek kaliteli render
                                ),
                              ),
                            ),
                            // ─── GERÇEK RAF RESMİ ───
                            Image.asset(
                              'assets/images/tema_kutusu.png',
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high, // Yüksek kaliteli render
                            ),
                            // ─── RAFLARDAKİ EŞYALAR ───
                            Positioned.fill(
                              child: Stack(
                                children: [
                                  // 1. Raf (En Üst)
                                  Align(alignment: const FractionalOffset(0.16, 0.23), child: _buildThemeItem(_themes[0])),
                                  Align(alignment: const FractionalOffset(0.50, 0.23), child: _buildThemeItem(_themes[1])),
                                  Align(alignment: const FractionalOffset(0.84, 0.23), child: _buildThemeItem(_themes[2])),
                                  // 2. Raf (Orta)
                                  Align(alignment: const FractionalOffset(0.16, 0.59), child: _buildThemeItem(_themes[3])),
                                  Align(alignment: const FractionalOffset(0.50, 0.59), child: _buildThemeItem(_themes[4])),
                                  Align(alignment: const FractionalOffset(0.84, 0.59), child: _buildThemeItem(_themes[5])),
                                  // 3. Raf (En Alt) - Üçüncü sıra çok üstte kaldığı için aşağı indirildi
                                  Align(alignment: const FractionalOffset(0.16, 0.95), child: _buildThemeItem(_themes[6])),
                                  Align(alignment: const FractionalOffset(0.50, 0.95), child: _buildThemeItem(_themes[7])),
                                  Align(alignment: const FractionalOffset(0.84, 0.95), child: _buildThemeItem(_themes[8])),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      ), // Yeni eklenen üst paddingin kapanışı
                      // 2. Ayıcık ve Kazan (DragTarget: Sürüklenen objeleri kabul edecek)
                      Positioned(
                        top: -75, 
                        left: 0,
                        right: 0,
                        child: Center(
                          child: DragTarget<Map<String, String>>(
                            onAccept: (theme) async {
                              setState(() {
                                _droppedTheme = theme['name'];
                              });
                              print("${theme['name']} kazana başarıyla fırlatıldı!");

                              // Sonraki ekrana (Karakter Seçimi) büyülü bir geçiş yap
                              // Geçiş yapmadan önce 1 saniye bekle
                              await Future.delayed(const Duration(milliseconds: 750));
                              if (!mounted) return;
                              Navigator.push(
                                context,
                                PageRouteBuilder(
                                  pageBuilder: (context, animation, secondaryAnimation) => LocationSelectionScreen(
                                    name: widget.name,
                                    age: widget.age,
                                    gender: widget.gender,
                                  ),
                                  transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                    const begin = Offset(1.0, 0.0);
                                    const end = Offset.zero;
                                    var curve = Curves.easeInOut;
                                    var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));
                                    return SlideTransition(
                                      position: animation.drive(tween),
                                      child: child,
                                    );
                                  },
                                  transitionDuration: const Duration(seconds: 1),
                                ),
                              ).then((_) {
                                if (mounted) {
                                  setState(() {
                                    _droppedTheme = null;
                                  });
                                }
                              });
                            },
                            builder: (context, candidateData, rejectedData) {
                              // Üzerine bir tema sürüklendiğinde hafifçe büyüme animasyonu
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                transform: candidateData.isNotEmpty 
                                    ? (Matrix4.identity()..scale(1.03)) 
                                    : Matrix4.identity(),
                                transformAlignment: Alignment.bottomCenter,
                                child: Transform.flip(flipX: true, child: Image.asset(
                                  'assets/images/ayicik_karistiriyor.webp', 
                                  width: 480,
                                  fit: BoxFit.contain, filterQuality: FilterQuality.high,
                                ),),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),

                // Raf ile buton arası sabit boşluk kaldırıldı ve Transform ile yukarı çekildi
                
                // ─── KENDİ TEMANI OLUŞTUR BUTONU ───
                Transform.translate(
                  offset: const Offset(0, -60), // Butonu kitaplığa doğru yukarı kaydırdık, // Resmin içindeki şeffaf boşluktan dolayı 30 piksel sağa çekildi, // Butonu sağa çekerek optik olarak ortaladık // Butonu kitaplığa doğru yukarı kaydırdık
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 50), // İçerik boyunu uzun tutmak ve alttaki beyazlığı yok etmek için padding geri eklendi
                    child: BouncingButton(
                      onTap: () => _showCustomThemePopup(context),
                      child: Center(
                      child: SizedBox(
                        width: 400,  // Oranla büyütüldü
                        height: 156, // 400 / 2.567 ≈ 156
                        child: Stack(
                          children: [
                            // ─── GÖLGE KATMANI ───
                            Transform.translate(
                              offset: const Offset(4, 6), // Gölge sağa ve aşağı düşsün
                              child: ImageFiltered(
                                imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0), // Yumuşak gölge
                                child: Image.asset(
                                  'assets/images/buton_kendi_tema.png',
                                  width: 400,
                                  height: 156,
                                  fit: BoxFit.fill,
                                  color: Colors.black.withOpacity(0.4), // Yarı saydam siyah
                                ),
                              ),
                            ),
                            // ─── GERÇEK BUTON RESMİ ───
                            Image.asset(
                              'assets/images/buton_kendi_tema.png',
                              width: 400,
                              height: 156,
                              fit: BoxFit.fill,
                            ),
                            Positioned(
                              top: 72,   // 156 * 0.545 - 13 ≈ 72
                              left: 70,
                              right: 70,
                              child: Transform.translate(
                                offset: const Offset(2, 0), // Resimdeki asimetriyi yenip tam ortaya oturtmak için 2 piksel sağa ittik
                                child: Text(
                                  'Kendi Temanı Yarat',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.berkshireSwash(
                                    fontSize: 18, 
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF4A2B0F),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ), // Transform.translate kapaması eklendi
                ), // Padding'in kapaması (eksik olan buydu)
                  ],
                ),
              ),
                // ─── GERİ BUTONU ───
                Positioned(
                  top: 16,
                  left: 0,
                  child: SafeArea(
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(Icons.chevron_left, color: Colors.black, size: 34),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ), // Closes Stack
      ), // Closes SizedBox.expand
      ), // Closes MagicTrailOverlay
    ); // Closes Scaffold
  }

  Widget _buildThemeCard(Map<String, String> theme, {bool isDragging = false}) {
    final color = Color(int.parse(theme['color']!));
    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Dairesel İkon Kısmı
          Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 3),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: isDragging ? 0.6 : 0.3),
                  blurRadius: isDragging ? 15 : 8,
                  offset: Offset(0, isDragging ? 8 : 4),
                )
              ],
            ),
            child: Center(
              child: Text(theme['emoji']!,
                  style: TextStyle(fontSize: isDragging ? 40 : 35)),
            ),
          ),
          const SizedBox(height: 4),
          // Tema İsmi
          Flexible(
            child: Text(
              theme['name']!,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: GoogleFonts.berkshireSwash(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: const Color(0xFFFFF8E1), // Ahşap rafta okunması için açık krem rengi
                shadows: [
                  const Shadow(color: Colors.black54, blurRadius: 2, offset: Offset(0, 1))
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSuccessDialog(Map<String, String> theme) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Harika Seçim!',
          textAlign: TextAlign.center,
          style: GoogleFonts.berkshireSwash(
            color: const Color(0xFF263238),
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              theme['emoji']!,
              style: const TextStyle(fontSize: 60),
            ),
            const SizedBox(height: 16),
            Text(
              '${widget.name}, ${theme['name']} macerasına hazır mısın?',
              textAlign: TextAlign.center,
              style: GoogleFonts.berkshireSwash(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF546E7A),
              ),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              // TODO: Asıl hikaye oluşturma sayfasına geçiş yapılacak
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Hikaye yükleniyor... 🚀'),
                  backgroundColor: Color(0xFFFF7043),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFE0B0),
              foregroundColor: const Color(0xFF263238),
              elevation: 4,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            child: Text(
              'Maceraya Başla!',
              style: GoogleFonts.berkshireSwash(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        ],
      ),
    );
  }

  void _showCustomThemePopup(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: EdgeInsets.zero, // Padding'i sıfırladık ki büyüyebilsin
          child: Transform.scale(
            scale: 1.35, // Görseli %35 daha büyük gösteriyoruz (şeffaf boşlukları telafi etmek için)
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Arka plan görseli
                Image.asset(
                  'assets/images/popup_kendi_tema.png',
                  fit: BoxFit.contain,
                  width: MediaQuery.of(context).size.width * 0.95,
                ),
                // Görselin üzerine binen görünmez/şeffaf etkileşim alanları
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final h = constraints.maxHeight;
                      final w = constraints.maxWidth;
                      return Stack(
                        children: [
                          // Üstteki parşömen üzerine yazılacak Başlık
                          Positioned(
                            top: h * 0.155, // Parşömenin tam ortasına indirildi
                            left: 4,      // Sağa fazla kaymıştı, hafifçe sola çekildi
                            right: 0,
                            child: Text(
                              'Masal Dünyam', 
                              textAlign: TextAlign.center,
                              style: GoogleFonts.berkshireSwash(
                                color: const Color(0xFF5D3A1A), 
                                fontSize: 15, // Parşömenin içine sığması için küçültüldü
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Positioned(
                            top: h * 0.44, 
                            left: w * 0.36, 
                            right: w * 0.28, // Sağ altın çerçeveye taşmaması için eski sınırına çekildi
                            height: h * 0.15,
                            child: Transform.translate(
                              offset: const Offset(0, -8), // Padding bug'a girdiği için yazıyı optik olarak doğrudan yukarı itiyoruz
                              child: Center(
                                child: TextField(
                                  maxLength: 30,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ\s]')),
                                  ],
                                  textAlign: TextAlign.center,
                                  decoration: const InputDecoration(
                                    counterText: '',
                                    filled: true,
                                    fillColor: Colors.transparent, 
                                    border: InputBorder.none,
                                    contentPadding: EdgeInsets.zero, // Bütün padding'ler sıfırlandı
                                  ),
                                  style: GoogleFonts.berkshireSwash(
                                    color: const Color(0xFF4A2B0F),
                                    fontWeight: FontWeight.w600,
                                    fontSize: 18, 
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // İptal Butonu (Kırmızı, sol alt)
                          Positioned(
                            top: h * 0.74, // Butonun tam ortasına oturması için düzeltildi
                            left: w * 0.25,
                            width: w * 0.25,
                            height: h * 0.12, 
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                color: Colors.transparent,
                                alignment: Alignment.center,
                                child: Text(
                                  'Vazgeç',
                                  style: GoogleFonts.berkshireSwash(
                                    color: const Color(0xFFFFE492),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Onay Butonu (Yeşil, sağ alt)
                          Positioned(
                            top: h * 0.74, // Butonun tam ortasına oturması için düzeltildi
                            right: w * 0.25,
                            width: w * 0.25,
                            height: h * 0.12,
                            child: GestureDetector(
                              onTap: () {
                                Navigator.of(context).pop();
                                // TODO: Temayı işle
                              },
                              child: Container(
                                color: Colors.transparent,
                                alignment: Alignment.center,
                                child: Text(
                                  'Ekle', // Sadece Ekle yapıldı
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.berkshireSwash(
                                    color: const Color(0xFFFFE492),
                                    fontSize: 16, 
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}










