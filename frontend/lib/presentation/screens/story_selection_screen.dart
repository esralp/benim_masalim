import 'dart:ui'; // ImageFilter için
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/bouncing_button.dart';
import '../widgets/magic_trail_overlay.dart';
import '../widgets/parchment_banner.dart';
import 'generating_story_screen.dart';
import 'story_request.dart';
import 'story_steps.dart';

/// Masal sihirbazının 7 adımının (Tema → Mekan → Görev → Ders → Ton →
/// Mevsim → Karakter) ortak ekranı. Hangi adımda olduğumuzu [stepIndex]
/// belirler; yazılar ve seçenekler story_steps.dart'tan gelir.
class StorySelectionScreen extends StatefulWidget {
  final StoryRequest request;
  final int stepIndex;

  const StorySelectionScreen({super.key, required this.request, this.stepIndex = 0});

  @override
  State<StorySelectionScreen> createState() => _StorySelectionScreenState();
}

class _StorySelectionScreenState extends State<StorySelectionScreen> {
  // Raftaki 9 kutunun konumları (3 raf x 3 kutu)
  static const _shelfSlots = [
    // 1. Raf (En Üst)
    FractionalOffset(0.16, 0.23), FractionalOffset(0.50, 0.23), FractionalOffset(0.84, 0.23),
    // 2. Raf (Orta)
    FractionalOffset(0.16, 0.59), FractionalOffset(0.50, 0.59), FractionalOffset(0.84, 0.59),
    // 3. Raf (En Alt) - Üçüncü sıra çok üstte kaldığı için aşağı indirildi
    FractionalOffset(0.16, 0.95), FractionalOffset(0.50, 0.95), FractionalOffset(0.84, 0.95),
  ];

  String? _droppedOption;
  bool _isGlobalDragging = false; // Kullanıcının şu an bir seçeneği sürükleyip sürüklemediğini takip eder

  SelectionStep get _step => storySteps[widget.stepIndex];

  // İlk adımın (Tema) orijinal tasarımı diğerlerinden biraz farklı:
  // seçimden sonra 750 ms bekleyip 1 saniyelik bir geçişle ilerliyor ve
  // popup yazıları biraz daha küçük.
  bool get _isFirstStep => widget.stepIndex == 0;

  /// Seçilen değeri isteğe yazıp sıradaki adıma (ya da son adımdan sonra
  /// masal üretim ekranına) geçer.
  Future<void> _goNext(String value, {bool custom = false}) async {
    var request = _step.apply(widget.request, StoryRequest.clean(value));
    if (custom) request = request.copyWith(usedCustomInput: true);

    final isLastStep = widget.stepIndex == storySteps.length - 1;
    final Widget next = isLastStep
        ? GeneratingStoryScreen(request: request)
        : StorySelectionScreen(request: request, stepIndex: widget.stepIndex + 1);

    await Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => next,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final tween = Tween(begin: const Offset(1.0, 0.0), end: Offset.zero)
              .chain(CurveTween(curve: Curves.easeInOut));
          return SlideTransition(position: animation.drive(tween), child: child);
        },
        transitionDuration: _isFirstStep ? const Duration(seconds: 1) : const Duration(milliseconds: 500),
      ),
    );
    // Geri dönülünce seçilen kutu rafta tekrar görünsün.
    if (mounted) setState(() => _droppedOption = null);
  }

  /// Kutuya dokununca ya da kazana fırlatınca çağrılır.
  Future<void> _select(SelectionOption option) async {
    setState(() => _droppedOption = option.name);
    if (_isFirstStep) {
      // Geçiş yapmadan önce kısa bir bekleme
      await Future.delayed(const Duration(milliseconds: 750));
      if (!mounted) return;
    }
    await _goNext(option.name);
  }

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

  Widget _buildOptionItem(SelectionOption option) {
    // Sadece Çerçeve, Tabela ve Yazı (110x110 sabit raf kutusu üzerine oturtulur)
    Widget itemWidget = _droppedOption == option.name ? const SizedBox(width: 110, height: 110) : SizedBox(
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
                Positioned(
                  top: 55,    // Resmin boyutunu hafif büyüttük deliği doldursun diye
                  bottom: 55,
                  left: 50,
                  right: 50,
                  child: ClipOval(
                    child: Transform.scale(
                      scale: 1.5, // GİZLİ SİLAH: Resmin içindeki beyaz sınırı kırpıp dışarı atar!
                      child: Image.asset(
                        option.image,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),

                // 1.2 Dış Çerçeve
                Image.asset(
                  'assets/images/gecis_efekti_on.webp',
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
                  'assets/images/gecis_efekti_arka.webp',
                  height: 280,
                  fit: BoxFit.contain,
                ),

                // 2.2 Tabelanın İçindeki Yazı
                Positioned(
                  top: 135,
                  left: 95,  // Kağıdın düz alanına %100 hapsetmek için çok daha daraltıldı
                  right: 95,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      option.name,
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

    return Draggable<SelectionOption>(
      data: option,
      onDragStarted: () => setState(() => _isGlobalDragging = true),
      onDragEnd: (details) => setState(() => _isGlobalDragging = false),
      onDraggableCanceled: (velocity, offset) => setState(() => _isGlobalDragging = false),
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
        onTap: () => _select(option),
        child: itemWidget,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final options = _step.options;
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
                    _buildProgressIndicator(storySteps.length, widget.stepIndex),
                    ParchmentBanner(
                      title: _step.title,
                      subtitle: _step.subtitle,
                    ),

                // Banner ile raf arasına boşluk ekleyerek ayıcık ve kitaplığı aşağı ittik
                const SizedBox(height: 70),

                // ─── RAF + AYICIK STACK (Sayfanın üst kısmında kalacak) ───
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. Raf (Arka plan) -> Artık Stack'in boyutunu kısıtlamadan kendi boyutunu belirliyor!
                    Padding(
                      padding: const EdgeInsets.only(top: 85), // Ayıcık hit-test alanı için aşağı itildi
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
                                  'assets/images/tema_kutusu.webp',
                                  fit: BoxFit.contain,
                                  color: Colors.black.withValues(alpha: 0.4), // Yarı saydam siyah
                                  filterQuality: FilterQuality.high, // Yüksek kaliteli render
                                ),
                              ),
                            ),
                            // ─── GERÇEK RAF RESMİ ───
                            Image.asset(
                              'assets/images/tema_kutusu.webp',
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high, // Yüksek kaliteli render
                            ),
                            // ─── RAFLARDAKİ EŞYALAR ───
                            Positioned.fill(
                              child: Stack(
                                children: [
                                  for (var i = 0; i < _shelfSlots.length && i < options.length; i++)
                                    Align(alignment: _shelfSlots[i], child: _buildOptionItem(options[i])),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      ),
                      // 2. Ayıcık ve Kazan (DragTarget: Sürüklenen objeleri kabul edecek)
                      Positioned(
                        top: -75,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: DragTarget<SelectionOption>(
                            onAcceptWithDetails: (details) => _select(details.data),
                            builder: (context, candidateData, rejectedData) {
                              // Üzerine bir seçenek sürüklendiğinde hafifçe büyüme animasyonu
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                transform: candidateData.isNotEmpty
                                    ? Matrix4.diagonal3Values(1.03, 1.03, 1.0)
                                    : Matrix4.identity(),
                                transformAlignment: Alignment.bottomCenter,
                                child: Transform.flip(flipX: true, child: Image.asset(
                                  'assets/images/ayicik_bos_kazan.webp',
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

                // ─── KENDİ SEÇENEĞİNİ OLUŞTUR BUTONU ───
                Transform.translate(
                  offset: const Offset(0, -60), // Butonu kitaplığa doğru yukarı kaydırdık
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 50), // İçerik boyunu uzun tutmak ve alttaki beyazlığı yok etmek için
                    child: BouncingButton(
                      onTap: _showCustomOptionPopup,
                      child: Center(
                      child: SizedBox(
                        width: 400,
                        height: 156, // 400 / 2.567 ≈ 156
                        child: Stack(
                          children: [
                            // ─── GÖLGE KATMANI ───
                            Transform.translate(
                              offset: const Offset(4, 6), // Gölge sağa ve aşağı düşsün
                              child: ImageFiltered(
                                imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0), // Yumuşak gölge
                                child: Image.asset(
                                  'assets/images/buton_kendi_tema.webp',
                                  width: 400,
                                  height: 156,
                                  fit: BoxFit.fill,
                                  color: Colors.black.withValues(alpha: 0.4), // Yarı saydam siyah
                                ),
                              ),
                            ),
                            // ─── GERÇEK BUTON RESMİ ───
                            Image.asset(
                              'assets/images/buton_kendi_tema.webp',
                              width: 400,
                              height: 156,
                              fit: BoxFit.fill,
                            ),
                            Positioned.fill(
                              child: Center(
                                child: Transform.translate(
                                  offset: const Offset(-6, 6), // Optik denge: K harfinin kuyruğu ve düğmenin gölgesi nedeniyle görsel merkez kullanıldı.
                                  child: Text(
                                    _step.customButtonText,
                                    textAlign: TextAlign.center,
                                    style: GoogleFonts.berkshireSwash(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF4A2B0F),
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

  /// "Kendi ... Yarat" butonuna basınca açılan, kullanıcının kendi
  /// değerini yazdığı popup.
  Future<void> _showCustomOptionPopup() async {
    final customInputController = TextEditingController();
    // Popup kapanınca girilen metni döndürür (Vazgeç'te null).
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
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
                  'assets/images/popup_kendi_tema.webp',
                  fit: BoxFit.contain,
                  width: MediaQuery.of(dialogContext).size.width * 0.95,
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
                                fontSize: _isFirstStep ? 15 : 18,
                                fontWeight: _isFirstStep ? FontWeight.w600 : FontWeight.bold,
                              ),
                            ),
                          ),
                          // Metin Giriş Alanı (Sarı kutunun tam üstüne)
                          Positioned(
                            top: h * 0.44,
                            left: w * 0.36,
                            right: w * 0.28, // Sağ altın çerçeveye taşmaması için
                            height: h * 0.15,
                            child: Transform.translate(
                              offset: const Offset(0, -8), // Yazıyı optik olarak yukarı itiyoruz
                              child: Center(
                                child: TextField(
                                  controller: customInputController,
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
                                    contentPadding: EdgeInsets.zero,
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
                            child: BouncingButton(
                              onTap: () => Navigator.of(dialogContext).pop(),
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
                            child: BouncingButton(
                              onTap: () {
                                final value = customInputController.text.trim();
                                if (value.isNotEmpty) Navigator.of(dialogContext).pop(value);
                              },
                              child: Container(
                                color: Colors.transparent,
                                alignment: Alignment.center,
                                child: Text(
                                  'Ekle',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.berkshireSwash(
                                    color: const Color(0xFFFFE492),
                                    fontSize: _isFirstStep ? 16 : 15,
                                    fontWeight: _isFirstStep ? FontWeight.w600 : FontWeight.bold,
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
    customInputController.dispose();

    // Yeni sayfayı kapanmış popup'ın değil, bu ekranın context'iyle açıyoruz.
    if (text != null && mounted) await _goNext(text, custom: true);
  }
}
