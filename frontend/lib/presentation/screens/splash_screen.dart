import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gif/gif.dart';
import 'package:google_fonts/google_fonts.dart';
import '../widgets/bouncing_button.dart';
import '../screens/loading_animation_screen.dart';
import '../screens/profile_screen.dart';
import 'global_state.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late GifController _gifController;
  int yas = 5;
  String seciliCinsiyet = 'Erkek';
  final TextEditingController _isimController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _gifController = GifController(vsync: this);
  }

  bool _isPrecaching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isPrecaching) {
      _isPrecaching = true;
      precacheImage(const AssetImage('assets/images/arkaplan_iki_bulut.jpg'), context);
      precacheImage(const AssetImage('assets/images/kitap.webp'), context);
      precacheImage(const AssetImage('assets/images/logo.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_ahsap_yeni.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_gumus_yeni.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_koyu_yeni.webp'), context);
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _gifController.dispose();
    _isimController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _isimController.text.trim();
    if (name.isEmpty || !_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          'Lütfen tüm bilgileri doldurun',
          textAlign: TextAlign.center,
          style: GoogleFonts.berkshireSwash(
            fontSize: 18,
            color: Colors.white,
            letterSpacing: 1.1,
          ),
        ),
        backgroundColor: const Color(0xFF5C3A16), // Koyu ahşap rengi
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFD9B45C), width: 2), // Altın sarısı çerçeve
        ),
        margin: const EdgeInsets.all(24),
        elevation: 8,
      ));
      return;
    }

    // Çocuğu GlobalState'e ekle
      GlobalState.profiles.add(ChildProfile(
        id: '${DateTime.now().millisecondsSinceEpoch}_${_isimController.text.trim()}',
        name: _isimController.text.trim(),
        age: yas,
        gender: seciliCinsiyet.toLowerCase(),
      ));
      GlobalState.activeProfileIndex = GlobalState.profiles.length - 1;

      // Cihaza kalıcı olarak kaydet: uygulama kapanıp açılsa da,
      // hatta telefon yeniden başlatılsa da bu profil burada duracak.
      // Sadece uygulama silinip yeniden yüklenirse sıfırlanır.
      await GlobalState.saveProfiles();

      if (!mounted) return;

      // Eğer birden fazla çocuk varsa (yani "Çocuk Ekle"den geldiyse) direkt Profil'e dön
      if (GlobalState.profiles.length > 1) {
        Navigator.of(context).pushAndRemoveUntil(
          PageRouteBuilder(
            pageBuilder: (context, a1, a2) => const ProfileScreen(),
            transitionsBuilder: (context, anim, a2, child) =>
                FadeTransition(opacity: anim, child: child),
            transitionDuration: const Duration(milliseconds: 600),
          ),
          (route) => false,
        );
      } else {
        // İlk defa giriyorsa Loading ekranına (Ana menüye) git
        Navigator.of(context).push(PageRouteBuilder(
          pageBuilder: (context, a1, a2) => LoadingAnimationScreen(
            name: _isimController.text.trim(),
            age: yas,
            gender: seciliCinsiyet.toLowerCase(),
          ),
          transitionsBuilder: (context, anim, a2, child) =>
              FadeTransition(opacity: anim, child: child),
          transitionDuration: const Duration(milliseconds: 600),
        ));
      }
    }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      // 1. Tam ekran yumuşak sarı degrade arka plan (Loading ekranı ile aynı)
      body: Container(
        height: size.height,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Color(0xFFFFF3E0), 
              Color(0xFFFFCC80)
            ],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.6],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: SizedBox(
              height: size.height - topPadding, // Klavye açılsa bile içerik boyutu sabit kalır, böylece ayı küçülmez
              child: Column(
                children: [
                  // 2. AYICIK KISMI (Ekrana göre esner)
                  Expanded(
                    flex: 30, // Ayıyı biraz yukarı çekmek için flex'i düşürdük (30)
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomCenter,
                      children: [
                        // ÇİMEN — en altta, tam genişlik
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: -45,
                          child: Image.asset(
                            'assets/images/cimen.webp',
                            fit: BoxFit.fitWidth,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        // AYICIK — çimenin üstünde
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: Stack(
                            alignment: Alignment.bottomCenter,
                            clipBehavior: Clip.none,
                            children: [
                              // GÖLGESİ
                              Transform.translate(
                                offset: const Offset(0, 9),
                                child: ImageFiltered(
                                  imageFilter: ImageFilter.blur(sigmaX: 11, sigmaY: 11),
                                  child: ColorFiltered(
                                    colorFilter: const ColorFilter.mode(Color(0x8C5C3A14), BlendMode.srcIn),
                                    child: Gif(
                                      image: const AssetImage('assets/images/waving_bear.webp'),
                                      controller: _gifController,
                                      fps: 24,
                                      autostart: Autostart.loop,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ),
                              // GERÇEK AYICIK
                              Gif(
                                image: const AssetImage('assets/images/waving_bear.webp'),
                                controller: _gifController,
                                fps: 24,
                                autostart: Autostart.loop,
                                onFetchCompleted: () => _gifController.repeat(),
                                fit: BoxFit.contain,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 3. ALT FORM KARTI
                  Expanded(
                    flex: 70, // Kart için oran (70)
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        image: const DecorationImage(
                          image: AssetImage('assets/images/parsomen_yirtik.webp'),
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                          filterQuality: FilterQuality.medium,
                          colorFilter: ColorFilter.mode(Color(0x3DFFD98A), BlendMode.srcATop),
                        ),
                      ),
                      child: Form(
                        key: _formKey,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(26, 30, 26, 12), // Taşmayı önlemek için paddingler kısıldı
                          // Küçük ekranlarda ve klavye açıkken form taşmasın, kaydırılabilsin.
                          child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: Column(
                            children: [
                              // BAŞLIK
                              Text(
                                "Macera Başlasın!",
                                style: GoogleFonts.berkshireSwash(fontSize: 24, fontWeight: FontWeight.w900, color: const Color(0xFF5C3A16)),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                "Kahramanımızı tanıyalım",
                                style: GoogleFonts.berkshireSwash(fontSize: 16, color: const Color(0xFF97785A)),
                              ),
                              const SizedBox(height: 10), // 20'den 10'a düşürüldü

                              // İSİM İNPUTU
                              _baslikliKutu("Kahraman'ın adı ne?", "assets/images/tuy_kalem.webp", 
                                TextFormField(
                                  maxLength: 30,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ\s]')),
                                  ],
                                  controller: _isimController,
                                  textCapitalization: TextCapitalization.words,
                                  style: GoogleFonts.berkshireSwash(fontWeight: FontWeight.bold, color: const Color(0xFF4A3728)),
                                  decoration: InputDecoration(
                                    counterText: '',
                                    hintText: "Kahramanın adı...",
                                    hintStyle: GoogleFonts.berkshireSwash(color: Colors.grey.shade400), // Daha silik ve gri
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                                  ),
                                )
                              ),
                              const SizedBox(height: 10), // 16'dan 10'a düşürüldü

                              // YAŞ SEÇİCİ
                              _baslikliKutu("Kaç yaşında?", "assets/images/kum_saati.webp", 
                                Row(
                                  children: [
                                    Expanded(
                                      child: BouncingButton(
                                        onTap: () => setState(() { if (yas > 1) yas--; }),
                                        child: const Padding(
                                          padding: EdgeInsets.all(8.0),
                                          child: Icon(Icons.remove, color: Color(0xFF6D4C41), size: 32),
                                        ),
                                      ),
                                    ),
                                    Container(width: 1, height: 24, color: const Color(0xFFD9B45C).withOpacity(0.45)), // Dikey ince çizgi
                                    Expanded(
                                      flex: 2,
                                      child: Center(
                                        child: Text(
                                          "$yas",
                                          style: GoogleFonts.berkshireSwash(fontSize: 28, fontWeight: FontWeight.w900, color: const Color(0xFF5C3A16)), // Çerçeve rengi ile aynı (Koyu kahve)
                                        ),
                                      ),
                                    ),
                                    Container(width: 1, height: 24, color: const Color(0xFFD9B45C).withOpacity(0.45)), // Dikey ince çizgi
                                    Expanded(
                                      child: BouncingButton(
                                        // Backend 1-14 yaş arasını kabul ediyor; uygulama çocuklar için 12'de sınırlıyor.
                                        onTap: () => setState(() { if (yas < 12) yas++; }),
                                        child: const Padding(
                                          padding: EdgeInsets.all(8.0),
                                          child: Icon(Icons.add, color: Color(0xFF6D4C41), size: 32),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              ),
                              const SizedBox(height: 10), // 16'dan 10'a düşürüldü

                              // CİNSİYET SEÇİMİ
                              Row(
                                children: [
                                  Image.asset('assets/images/magic_mirror.webp', height: 28),
                                  const SizedBox(width: 8),
                                  Text(
                                    "Kız mı, Erkek mi?",
                                    style: GoogleFonts.berkshireSwash(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF5C3A16)
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6), // 10'dan 6'ya düşürüldü
                              Row(
                                children: [
                                  Expanded(child: _cinsiyetKarti('Kız', 'assets/images/avatar_kiz_cocuk.webp', seciliCinsiyet == 'Kız')),
                                  const SizedBox(width: 15),
                                  Expanded(child: _cinsiyetKarti('Erkek', 'assets/images/avatar_erkek_cocuk.webp', seciliCinsiyet == 'Erkek')),
                                ],
                              ),
                              
                              const SizedBox(height: 6), // 16'dan 6'ya düşürüldü



                              // KAHRAMAN EKLE BUTONU (GERİ GETİRİLDİ VE ORTALANDI)
                              BouncingButton(
                                onTap: _submit,
                                child: Transform.translate(
                                  offset: const Offset(8, 0), // Kullanıcının isteği: TÜM BUTONU sağa çek (göz yanılmasına karşı)
                                  child: Transform.scale(
                                    scale: 1.55, 
                                    child: Stack(
                                    alignment: Alignment.center,
                                    clipBehavior: Clip.none,
                                    children: [
                                      // GÖLGE KATMANI
                                      Transform.translate(
                                        offset: const Offset(0, 6), // Scale(1.55) ile çarpılacağı için offset'i kıstık (~9px)
                                        child: ImageFiltered(
                                          imageFilter: ImageFilter.blur(sigmaX: 7, sigmaY: 7), // Scale(1.55) ile ~11px
                                          child: Container(
                                            width: double.infinity, 
                                            height: 100, 
                                            decoration: const BoxDecoration(
                                              image: DecorationImage(
                                                image: AssetImage('assets/images/buton_kendi_tema.webp'),
                                                fit: BoxFit.fill,
                                                colorFilter: ColorFilter.mode(Color(0x8C5C3A14), BlendMode.srcIn), 
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // GERÇEK BUTON
                                      Container(
                                        width: double.infinity, 
                                        height: 100, 
                                        decoration: const BoxDecoration(
                                          image: DecorationImage(
                                            image: AssetImage('assets/images/buton_kendi_tema.webp'),
                                            fit: BoxFit.fill, 
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Transform.translate(
                                          offset: const Offset(-6, 5), // Optik ortalama: Sola ve aşağı kaydırıldı
                                          child: Text(
                                            "Kahraman Ekle", 
                                            textAlign: TextAlign.center, 
                                              style: GoogleFonts.berkshireSwash(
                                                fontSize: 18, 
                                                fontWeight: FontWeight.w900, 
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
                              const SizedBox(height: 20), // Altından normal bir boşluk bırakarak yukarı ittik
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
          ),
        ),
      ),
    );
  }

  // --- ÖZEL WIDGET TASARIMLARI ---

  Widget _baslikliKutu(String baslik, String iconPath, Widget icerik) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Image.asset(iconPath, height: 28),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                baslik,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.berkshireSwash(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF5C3A16)
                )
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          height: 58,
          decoration: BoxDecoration(
            color: const Color(0xFFFBF3DF),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF5C3A16), width: 2), // Çerçeve rengi koyu kahve yapıldı
            boxShadow: const [
              BoxShadow(
                color: Color(0x8C5C3A14), // Ana ekrandaki gölge rengi (%55 koyu kahve)
                blurRadius: 11,
                offset: Offset(0, 9),
              ),
            ],
          ),
          child: Center(child: icerik),
        ),
      ],
    );
  }

  Widget _cinsiyetKarti(String baslik, String imagePath, bool isSelected) {
    return BouncingButton(
      onTap: () => setState(() => seciliCinsiyet = baslik),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: const EdgeInsets.symmetric(vertical: 10), // Boyutu azaltmak için padding düşürüldü (14 -> 10)
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFFF0CC) : const Color(0xFFFBF3DF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? const Color(0xFFDFA324) : const Color(0xFFD9B45C).withOpacity(0.40),
            width: isSelected ? 2.5 : 1.5,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x8C5C3A14), // Ana ekrandaki gölge rengi (%55 koyu kahve)
              blurRadius: 11,
              offset: Offset(0, 9),
            ),
          ],
        ),
        child: Column(
          children: [
            ClipOval(
              child: Image.asset(imagePath, height: 50, width: 50, fit: BoxFit.cover),
            ),
            const SizedBox(height: 4),
            Text(
              baslik,
              style: GoogleFonts.berkshireSwash(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: isSelected ? Colors.orange.shade800 : Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
