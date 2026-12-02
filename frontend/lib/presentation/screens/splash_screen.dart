import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/content_filter.dart';
import '../../services/name_privacy.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/magic_snack.dart';
import '../widgets/routes.dart';
import '../screens/loading_animation_screen.dart';
import 'global_state.dart';

/// Kahraman (çocuk profili) ekleme ve DÜZENLEME formu.
///
/// [editing] verilirse form o profilin bilgileriyle dolu açılır; "Kaydet" ile ad, yaş ve cinsiyet
/// güncellenir (kimlik, masallar, okuma sayısı ve başarımlar korunur). Değişiklik olduysa
/// sayfa `true` ile kapanır.
class SplashScreen extends StatefulWidget {
  final ChildProfile? editing;

  const SplashScreen({super.key, this.editing});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with WidgetsBindingObserver {
  int yas = 5;
  String seciliCinsiyet = 'Erkek';
  final TextEditingController _isimController = TextEditingController();

  /// "Kahraman Ekle"ye art arda basılınca aynı çocuk iki kez eklenmesin.
  bool _submitting = false;

  bool get _isEditing => widget.editing != null;

  /// Başka bir çocuk ekleniyorsa ya da bir profil düzenleniyorsa (yani Profil ekranından
  /// gelindiyse) vazgeçip geri dönülebilmeli. İlk kurulumda geri dönülecek bir yer yok.
  bool get _canCancel => (_isEditing || GlobalState.profiles.isNotEmpty) && Navigator.canPop(context);

  /// Üstten bırakılan boşluk (durum çubuğu), bugüne kadar görülen EN BÜYÜK değerde sabit
  /// tutulur. Telefon durum çubuğunu gösterip gizlese bile sayfa yeniden ölçülüp sıçramaz.
  double _topInset = 0;

  /// Klavye açık mı? Ayıcık animasyonunu durdurmak için dinlenir. (ValueNotifier: klavye
  /// animasyonunun her karesinde bütün sayfa yeniden kurulmasın, yalnızca ayıcık bölgesi.)
  final ValueNotifier<bool> _keyboardVisible = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Düzenlemede mevcut bilgiler aynen forma aktarılır.
    final editing = widget.editing;
    if (editing != null) {
      _isimController.text = editing.name;
      yas = editing.age.clamp(1, 12);
      seciliCinsiyet = editing.gender.toLowerCase() == 'kız' ? 'Kız' : 'Erkek';
    }
  }

  /// Klavye açılıp kapanırken ayıcık animasyonunu durdurur/sürdürür. Klavye açıkken ayıcığın
  /// kare kare (bulanık gölgesiyle birlikte) çizilmesi klavyenin akıcılığını bozuyordu;
  /// ayıcık zaten yazarken görünmüyor ya da önemsiz.
  @override
  void didChangeMetrics() {
    if (!mounted) return;
    _keyboardVisible.value = View.of(context).viewInsets.bottom > 0;
  }

  bool _isPrecaching = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Yalnızca üst boşluğa bağlanıyoruz (klavye hareketleri bu sayfayı yeniden kurmaz).
    final top = MediaQuery.viewPaddingOf(context).top;
    if (top > _topInset) _topInset = top;
    if (!_isPrecaching) {
      _isPrecaching = true;
      precacheImage(const AssetImage('assets/images/arkaplan_iki_bulut.jpg'), context);
      precacheImage(const AssetImage('assets/images/kitap.webp'), context);
      precacheImage(const AssetImage('assets/images/logo.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_ahsap_yeni.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_gumus_yeni.webp'), context);
      precacheImage(const AssetImage('assets/images/buton_koyu_yeni.webp'), context);
      // Bu ekranın kendi görselleri: ayıcık (ilk karesi) hemen hazır olsun.
      precacheImage(const AssetImage('assets/images/waving_bear.webp'), context);
      precacheImage(const AssetImage('assets/images/cimen.webp'), context);
      precacheImage(const AssetImage('assets/images/parsomen_yirtik.webp'), context);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _keyboardVisible.dispose();
    _isimController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    // Ad nasıl yazılırsa yazılsın baş harfi büyük kaydedilir ("alperen" → "Alperen"); masala da öyle girer.
    final name = NamePrivacy.properName(_isimController.text);
    if (name.isEmpty) {
      showMagicSnack(ScaffoldMessenger.of(context), 'Lütfen tüm bilgileri doldurun');
      return;
    }
    // Ad sunucuya gitmez (masala telefonda eklenir); küfür ve uygunsuz sözcükler yalnızca burada
    // engellenebilir. Hem yeni kahraman hem düzenleme bu yoldan geçer.
    if (ContentFilter.isBlocked(name)) {
      showMagicSnack(ScaffoldMessenger.of(context), 'Bu isim kullanılamaz. Lütfen başka bir isim yazın.');
      return;
    }

    _submitting = true;
    if (_isEditing) {
      await _saveEdit(name);
      return;
    }
    final cameFromProfile = _canCancel; // Başka bir çocuk ekleniyor mu?

    // Çocuğu GlobalState'e ekle
    final profile = ChildProfile(
      id: '${DateTime.now().millisecondsSinceEpoch}_$name',
      name: name,
      age: yas,
      gender: seciliCinsiyet.toLowerCase(),
    );
    final previousIndex = GlobalState.activeProfileIndex;
    GlobalState.profiles.add(profile);
    GlobalState.activeProfileIndex = GlobalState.profiles.length - 1;

    try {
      // Cihaza kalıcı olarak kaydet: uygulama kapanıp açılsa da,
      // hatta telefon yeniden başlatılsa da bu profil burada duracak.
      // Sadece uygulama silinip yeniden yüklenirse sıfırlanır.
      await GlobalState.saveProfiles();
    } catch (e) {
      // Kayıt başarısız olursa yarım kalan profili (nesne kimliğiyle: aynı
      // adlı başka bir çocuğa dokunmadan) listeden çıkar, tekrar denemeye izin ver.
      GlobalState.profiles.remove(profile);
      GlobalState.activeProfileIndex = previousIndex;
      _submitting = false;
      if (mounted) {
        showMagicSnack(ScaffoldMessenger.of(context), 'Kahraman kaydedilemedi. Lütfen tekrar deneyin.');
      }
      return;
    }

    if (!mounted) return;

    if (cameFromProfile) {
      // "Kahraman Ekle"den gelindiyse Profil ekranına geri dön. (pop ile
      // dönüyoruz; yığındaki diğer sayfaları silmek ana menüyü de kaldırıp
      // Android geri tuşunun uygulamadan çıkmasına yol açıyordu.)
      Navigator.of(context).pop();
    } else {
      // İlk kurulum: kayıt formunu yığından KALDIR. (Eskiden menü formun
      // üstüne açılıyordu; geri tuşu forma dönüp ikinci bir çocuk eklettiriyordu.)
      Navigator.of(context).pushAndRemoveUntil(
        AppRoutes.fade(const LoadingAnimationScreen()),
        (route) => false,
      );
    }
  }

  /// Düzenlenen profili günceller. Kimlik, masallar, okuma sayısı ve başarımlar korunur.
  /// Kayıt başarısız olursa eski hâline döner. Değişiklik olduysa sayfa true ile kapanır.
  Future<void> _saveEdit(String name) async {
    final original = widget.editing!;
    final index = GlobalState.profiles.indexWhere((p) => p.id == original.id);
    if (index < 0) {
      // Profil bu sırada silinmiş: kaydedecek bir şey yok.
      if (mounted) Navigator.of(context).pop(false);
      return;
    }
    final current = GlobalState.profiles[index];
    final gender = seciliCinsiyet.toLowerCase();
    if (current.name == name && current.age == yas && current.gender == gender) {
      if (mounted) Navigator.of(context).pop(false); // Değişiklik yok.
      return;
    }

    GlobalState.profiles[index] = current.copyWith(name: name, age: yas, gender: gender);
    try {
      await GlobalState.saveProfiles();
    } catch (e) {
      GlobalState.profiles[index] = current;
      _submitting = false;
      if (mounted) {
        showMagicSnack(ScaffoldMessenger.of(context), 'Değişiklikler kaydedilemedi. Lütfen tekrar deneyin.');
      }
      return;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    // Yalnızca ekran boyutuna bağlanıyoruz: klavye animasyonunun her karesinde bu
    // sayfa baştan kurulmasın (eskiden MediaQuery.of bütün değişikliklere bağlıydı).
    final size = MediaQuery.sizeOf(context);
    final topPadding = _topInset;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      // 1. Tam ekran yumuşak sarı degrade arka plan (Loading ekranı ile aynı)
      body: Stack(
        children: [
      Positioned.fill(
        child: DecoratedBox(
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
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          // Kaydırma alanı, klavye açılınca görünen alana küçülür; içerik ise ekran
          // boyunda sabit kalır (ayıcık küçülmez). Klavye kapalıyken ikisi eşittir: kayma yok.
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: SizedBox(
              height: size.height - topPadding,
              child: Column(
                children: [
                  // 2. AYICIK KISMI (Ekrana göre esner)
                  Expanded(
                    flex: 30, // Ayıyı biraz yukarı çekmek için flex'i düşürdük (30)
                    // Ayıcığın kareleri kendi katmanında çizilir; her karede parşömen zeminini
                    // ve yazıları yeniden çizmek gerekmez.
                    child: RepaintBoundary(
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
                        // AYICIK — çimenin üstünde.
                        // Animasyonlu WebP'yi Flutter kendi oynatır: kareleri tek tek, ihtiyaç oldukça
                        // çözer (ilk kare anında görünür, bellek az). Gölge ve ayıcık AYNI görseli
                        // paylaştığı için kareleri birebir senkron kalır. Klavye açıkken TickerMode
                        // kapatılır ve animasyon durur.
                        Align(
                          alignment: Alignment.bottomCenter,
                          child: ValueListenableBuilder<bool>(
                            valueListenable: _keyboardVisible,
                            builder: (context, keyboardVisible, bear) => TickerMode(enabled: !keyboardVisible, child: bear!),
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
                                      child: Image.asset(
                                        'assets/images/waving_bear.webp',
                                        fit: BoxFit.contain,
                                        gaplessPlayback: true,
                                      ),
                                    ),
                                  ),
                                ),
                                // GERÇEK AYICIK
                                Image.asset(
                                  'assets/images/waving_bear.webp',
                                  fit: BoxFit.contain,
                                  gaplessPlayback: true,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    ),
                  ),

                  // 3. ALT FORM KARTI
                  Expanded(
                    flex: 70, // Kart için oran (70)
                    child: RepaintBoundary(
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
                      child: Padding(
                          padding: const EdgeInsets.fromLTRB(26, 30, 26, 12), // Taşmayı önlemek için paddingler kısıldı
                          // Küçük ekranlarda ve klavye açıkken form taşmasın, kaydırılabilsin.
                          child: SingleChildScrollView(
                          physics: const ClampingScrollPhysics(),
                          child: Column(
                            children: [
                              // BAŞLIK
                              Text(
                                _isEditing ? "Kahramanı Düzenle" : "Macera Başlasın!",
                                style: GoogleFonts.berkshireSwash(fontSize: 24, fontWeight: FontWeight.w900, color: const Color(0xFF5C3A16)),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _isEditing ? "Bilgileri güncelleyelim" : "Kahramanımızı tanıyalım",
                                style: GoogleFonts.berkshireSwash(fontSize: 16, color: const Color(0xFF97785A)),
                              ),
                              const SizedBox(height: 10), // 20'den 10'a düşürüldü

                              // İSİM İNPUTU
                              _baslikliKutu("Kahraman'ın adı ne?", "assets/images/tuy_kalem.webp", 
                                TextFormField(
                                  maxLength: 30,
                                  // Ad yazılırken otomatik düzeltme/öneri şeridi gerekmez; klavyeyi
                                  // hafifletir ve "Ela" gibi adların "Ele"ye düzeltilmesini önler.
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  textInputAction: TextInputAction.done,
                                  // Kutunun dışına dokununca klavye kapansın (altta "Kahraman Ekle" var).
                                  onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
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
                                        semanticLabel: 'Yaşı azalt',
                                        onTap: () => setState(() { if (yas > 1) yas--; }),
                                        child: const Padding(
                                          padding: EdgeInsets.all(8.0),
                                          child: Icon(Icons.remove, color: Color(0xFF6D4C41), size: 32),
                                        ),
                                      ),
                                    ),
                                    Container(width: 1, height: 24, color: const Color(0xFFD9B45C).withValues(alpha: 0.45)), // Dikey ince çizgi
                                    Expanded(
                                      flex: 2,
                                      child: Center(
                                        child: Text(
                                          "$yas",
                                          style: GoogleFonts.berkshireSwash(fontSize: 28, fontWeight: FontWeight.w900, color: const Color(0xFF5C3A16)), // Çerçeve rengi ile aynı (Koyu kahve)
                                        ),
                                      ),
                                    ),
                                    Container(width: 1, height: 24, color: const Color(0xFFD9B45C).withValues(alpha: 0.45)), // Dikey ince çizgi
                                    Expanded(
                                      child: BouncingButton(
                                        semanticLabel: 'Yaşı artır',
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
                                sound: ButtonSound.wood, // tahta buton (buton_kendi_tema.webp)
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
                                            _isEditing ? "Kaydet" : "Kahraman Ekle",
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
      ),
          // Başka bir çocuk ekleniyorsa vazgeçip Profil ekranına dönebilmek için.
          // (İlk kurulumda geri dönülecek bir yer olmadığı için görünmez.)
          if (_canCancel)
            Positioned(
              top: topPadding + 10,
              left: 12,
              child: MagicIconButton.back(
                tooltip: 'Vazgeç',
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
        ],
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
            color: isSelected ? const Color(0xFFDFA324) : const Color(0xFFD9B45C).withValues(alpha: 0.40),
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
