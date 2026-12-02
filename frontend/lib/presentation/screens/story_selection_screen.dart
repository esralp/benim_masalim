import 'dart:math' as math;
import 'dart:ui'; // ImageFilter için
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/billing_service.dart';
import '../../services/content_filter.dart';
import '../../services/credits_service.dart';
import '../../services/pending_story_request.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/credits_paywall.dart';
import '../widgets/magic_icon_button.dart';
import '../widgets/magic_trail_overlay.dart';
import '../widgets/parchment_banner.dart';
import '../widgets/routes.dart';
import '../widgets/shrunk_hit_area.dart';
import 'generating_story_screen.dart';
import 'story_request.dart';
import 'story_steps.dart';

/// Masal sihirbazının 7 adımının (Tema → Mekan → Görev → Ders → Ton →
/// Mevsim → Karakter) ortak ekranı. Hangi adımda olduğumuzu [stepIndex]
/// belirler; yazılar ve seçenekler story_steps.dart'tan gelir.
class StorySelectionScreen extends StatefulWidget {
  final StoryRequest request;
  final int stepIndex;

  /// İlk adımda masal haklarını sorgulayan fonksiyon. Normalde null (gerçek servis
  /// kullanılır); testlerde sahte bir cevap vermek için.
  @visibleForTesting
  final Future<CreditsState?> Function()? creditsLookup;

  /// Testlerde gerçek Google Play yerine sahte mağaza.
  @visibleForTesting
  final BillingGateway? billing;

  const StorySelectionScreen({
    super.key,
    required this.request,
    this.stepIndex = 0,
    this.creditsLookup,
    this.billing,
  });

  @override
  State<StorySelectionScreen> createState() => _StorySelectionScreenState();
}

/// Ayıcığın (ve kazanın) raf tahtasına basması için resmin üst kenarının konumu.
///
/// Eskiden sabit `top: -75` kullanılıyordu. Ama raf ekran genişliğine göre büyüyüp küçülür,
/// ayıcık ise en fazla 480 genişlikte çizilir; ikisi farklı oranlarla ölçeklendiği için
/// ayaklar ancak ~411 genişlikli ekranlarda tahtaya basıyordu: 360 genişlikte ~18 birim havada,
/// tablette ~7 birim havada kalıyordu. Artık konum, resimlerdeki ölçülmüş noktalardan
/// hesaplanır ve her ekranda aynı yere basar.
///
/// [width]: raf + ayıcık alanının genişliği (rafın sağında/solunda 5'er boşluk var).
@visibleForTesting
double bearTopForWidth(double width) {
  const shelfTopPadding = 85.0; // raf, alanın üstünden bu kadar aşağıda başlar
  const shelfSidePadding = 5.0;
  const shelfTopFrac = 159 / 1300; // tema_kutusu.webp (1300 px): üst tahtanın üst kenarı 159. satır
  const feetFrac = 437 / 854; // ayicik_bos_kazan.webp (854 px genişlik): ayak tabanı 437. satır
  const sink = 3.0; // ayaklar tahtanın arka kenarına değil, biraz üstüne bassın
  final shelfTop = shelfTopPadding + (width - 2 * shelfSidePadding) * shelfTopFrac;
  final bearWidth = math.min(480.0, width); // resim 480 istenir ama alandan geniş çizilemez
  return shelfTop + sink - bearWidth * feetFrac;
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

  /// Sürüklenen kutunun ekrandaki ölçeği (sayfa küçültülmüşse < 1). Bkz. `dragAnchorStrategy`.
  final ValueNotifier<double> _dragScale = ValueNotifier<double>(1.0);

  @override
  void dispose() {
    _dragScale.dispose();
    super.dispose();
  }

  /// Bir seçim yapılıp sıradaki sayfa açılırken true olur. Bu sürede başka bir
  /// kutuya dokunulursa ya da popup açılırsa yok sayılır; yoksa (özellikle seçimden
  /// sonraki kısa beklemede) iki sayfa üst üste açılabiliyordu.
  bool _navigating = false;

  /// Seçimden sonra, sayfa geçişinden önceki kısa bekleme: seçilen kutu raftan kalkar,
  /// seçimin görülmesi için zaman tanır. TÜM adımlarda aynıdır.
  static const Duration _selectPause = Duration(milliseconds: 250);

  SelectionStep get _step => storySteps[widget.stepIndex];

  // İlk adımın (Tema) popup yazıları biraz daha küçük ve masal hakkı yalnızca burada
  // sorgulanır. (Sayfa geçişi artık tüm adımlarda aynıdır.)
  bool get _isFirstStep => widget.stepIndex == 0;

  @override
  void initState() {
    super.initState();
    // Masal hakkı yoksa kullanıcı 7 adımı doldurup sonunda öğrenmesin: en başta söyle ve hak
    // alma seçeneği sun. (Haklar alınamazsa sessizce devam edilir; asıl kontrol zaten masal
    // yazılırken backend'de yapılıyor.)
    if (_isFirstStep) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkCredits());
    }
  }

  Future<void> _checkCredits() async {
    final credits = await (widget.creditsLookup ?? CreditsService.instance.refresh)();
    if (!mounted || credits == null || credits.hasCredits) return;
    // Telefona ulaşmamış bir masal varsa yeni hak istenmeden yeniden yazdırılabilir (sunucu karar verir).
    if (await PendingStoryRequest.hasUnresolved() || !mounted) return;

    final bought = await CreditsPaywall.offer(context, credits: credits, billing: widget.billing);
    // Hak alınmadıysa: kullanıcı bu sırada ilerlemiş olabilir; hangi adımda olursa olsun ana menüye dön.
    if (!bought && mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  /// Seçilen değeri isteğe yazıp sıradaki adıma (ya da son adımdan sonra
  /// masal üretim ekranına) geçer.
  Future<void> _goNext(String value, {bool custom = false}) async {
    var request = _step.apply(widget.request, StoryRequest.clean(value));
    if (custom) request = request.copyWith(usedCustomInput: true);

    final isLastStep = widget.stepIndex == storySteps.length - 1;
    final Widget next = isLastStep
        ? GeneratingStoryScreen(request: request)
        : StorySelectionScreen(request: request, stepIndex: widget.stepIndex + 1);

    // Bütün adımlarda (ve son adımdan üretim ekranına) aynı geçiş: uygulamanın ortak
    // "sağdan kayma" geçişi. Eskiden ilk adım 1 sn'lik yavaş, diğerleri 500 ms'lik ani bir
    // geçişle açılıyordu; adımlar birbirinden farklı hissettiriyordu.
    await Navigator.push(context, AppRoutes.slide(next));
    // Geri dönülünce seçilen kutu rafta tekrar görünsün.
    if (mounted) setState(() => _droppedOption = null);
  }

  /// Kutuya dokununca ya da kazana fırlatınca çağrılır.
  Future<void> _select(SelectionOption option) async {
    if (_navigating) return; // Zaten bir seçim işleniyor.
    _navigating = true;
    setState(() => _droppedOption = option.name);
    try {
      // Geçişten önce kısa bir bekleme (her adımda aynı).
      await Future.delayed(_selectPause);
      if (!mounted) return;
      await _goNext(option.name);
    } finally {
      _navigating = false;
    }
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

  Widget _buildOptionItem(SelectionOption option, double hitSide) {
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
                // Bu değerler çerçevenin (gecis_efekti_on.webp, 170x180'e
                // gerilmiş) içindeki boşluktan ölçüldü: boşluk ~63x55'lik bir
                // elips, merkezi (85.5, 86.6). Kenarlar halkanın altına birkaç
                // piksel girer ki aralık kalmasın ama halkanın dışına taşmasın.
                Positioned(
                  top: 57,
                  bottom: 64,
                  left: 52,
                  right: 51,
                  child: ClipOval(
                    child: Transform.scale(
                      scale: 1.0, // Yeni tema görselleri çerçevesiz; büyütme resmin çoğunu kırpıyordu.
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

    // Ekran okuyucu (TalkBack/VoiceOver) kullanan biri de seçim yapabilsin: kutu, adıyla
    // okunan ve çift dokunuşla seçilen bir düğme olarak tanıtılır.
    return Semantics(
      button: true,
      label: option.name,
      excludeSemantics: true,
      onTap: () => _select(option),
      child: Draggable<SelectionOption>(
      data: option,
      onDragStarted: () => setState(() => _isGlobalDragging = true),
      onDragEnd: (details) => setState(() => _isGlobalDragging = false),
      onDraggableCanceled: (velocity, offset) => setState(() => _isGlobalDragging = false),
      // Sayfa küçük ekranda küçültülmüşse (FittedBox) kutunun ekrandaki gerçek ölçeği 1'den
      // küçüktür. Parmağın altındaki kutu da aynı oranda küçük olmalı ve parmağa göre
      // kaymamalı; bu yüzden tutuş noktasını ve kutu boyutunu bu ölçekle çarpıyoruz.
      // (Ölçek 1 ise, yani küçültme yoksa, davranış eskisiyle birebir aynıdır.)
      dragAnchorStrategy: (draggable, context, position) {
        final box = context.findRenderObject()! as RenderBox;
        // Yalnızca x-y düzleminin ölçeği alınır. (getMaxScaleOnAxis z eksenini de katar; o
        // eksen 2B dönüşümlerde hep 1 olduğu için sonuç küçültülmüş sayfada da 1 çıkardı.)
        final m = box.getTransformTo(null).storage;
        final scale = math.sqrt(m[0] * m[0] + m[1] * m[1]);
        _dragScale.value = scale;
        return box.globalToLocal(position) * scale;
      },
      feedback: ValueListenableBuilder<double>(
        valueListenable: _dragScale,
        builder: (context, scale, child) => Transform.scale(
          scale: scale,
          alignment: Alignment.topLeft,
          child: child,
        ),
        child: Material(
          color: Colors.transparent,
          child: Transform.scale(
            scale: 1.1,
            child: itemWidget,
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.4,
        child: itemWidget,
      ),
      // Dokunma alanı, görünümü bozmadan komşu kutularla çakışmayacak kadar daraltılır.
      child: ShrunkHitArea(
        hitSize: Size(hitSide, hitSide),
        child: GestureDetector(
          onTap: () => _select(option),
          child: itemWidget,
        ),
      ),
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
                // Sayfa SABİT durur, kaydırılmaz. İçerik ekranın yüksekliğinden uzunsa
                // (çoğu telefonda öyle) bütün sayfa orantılı olarak küçülür; böylece
                // raflar, ayıcık ve alttaki "Kendi ... Yarat" butonu her zaman görünür.
                // Yeterli yer varsa olduğu gibi (küçültülmeden) çizilir.
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, area) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.topCenter,
                      child: SizedBox(
                        width: area.maxWidth,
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
                            // Raf ve bulanık gölgesi hiç değişmez; kendi katmanında çizilip saklanır.
                            // (Yoksa ayıcık animasyonunun her karesinde bulanıklık yeniden hesaplanırdı.)
                            RepaintBoundary(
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
                                ],
                              ),
                            ),
                            // ─── RAFLARDAKİ EŞYALAR ───
                            Positioned.fill(
                              child: LayoutBuilder(
                                builder: (context, shelf) {
                                  // Kutular Align(FractionalOffset) ile yerleşir: komşu merkezler
                                  // yatayda 0.34*(W-110), dikeyde 0.36*(H-110) kadar ayrık. Dokunma
                                  // alanı bundan büyük olursa komşu kutuların alanları çakışır.
                                  final hit = math.max(
                                    56.0,
                                    math.min(110.0, math.min(0.34 * (shelf.maxWidth - 110), 0.36 * (shelf.maxHeight - 110)) - 2),
                                  );
                                  return Stack(
                                    children: [
                                      for (var i = 0; i < _shelfSlots.length && i < options.length; i++)
                                        Align(alignment: _shelfSlots[i], child: _buildOptionItem(options[i], hit)),
                                    ],
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      ),
                      // 2. Ayıcık ve Kazan (DragTarget: Sürüklenen objeleri kabul edecek)
                      // Ayaklar her ekran genişliğinde raf tahtasına basar (bkz. bearTopForWidth).
                      Positioned(
                        top: bearTopForWidth(area.maxWidth),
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
                                // Ayıcık 320 karelik bir animasyon ve sayfa açık kaldıkça oynar. Her karesi
                                // yalnızca kendi katmanını yeniden çizer; raf ve kutular etkilenmez.
                                child: RepaintBoundary(
                                  child: Transform.flip(flipX: true, child: Image.asset(
                                    'assets/images/ayicik_bos_kazan.webp',
                                    width: 480,
                                    fit: BoxFit.contain, filterQuality: FilterQuality.medium,
                                  ),),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),

                // ─── KENDİ SEÇENEĞİNİ OLUŞTUR BUTONU ───
                // Buton, kitaplığa doğru 60 px yukarı kaydırılmış çizilir (eskisiyle birebir aynı
                // görünüm ve dokunma alanı). Sayfa kaydırılmadığı için, kaydırılan payın ve
                // eskiden altta bırakılan 50 px'lik boşluğun düzende yer tutmasına gerek yok:
                // düzen yüksekliği 156 - 60 = 96. Böylece çoğu telefonda sayfa küçültülmeden sığar.
                SizedBox(
                  height: 96,
                  child: OverflowBox(
                    alignment: Alignment.topCenter,
                    minHeight: 0,
                    maxHeight: 156,
                    child: Transform.translate(
                    offset: const Offset(0, -60),
                    child: BouncingButton(
                      onTap: _showCustomOptionPopup,
                      sound: ButtonSound.wood, // tahta buton (buton_kendi_tema.webp)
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
                                  // Tahtanın yazı alanı ~220 px (köşe süsleri hariç); uzun yazı ("Kendi Kahramanınızı Yaratın")
                                  // taşmasın diye tek satırda hafifçe küçültülür, kısalar 18 punto kalır.
                                  child: SizedBox(
                                    width: 212,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _step.customButtonText,
                                        textAlign: TextAlign.center,
                                        maxLines: 1,
                                        style: GoogleFonts.berkshireSwash(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF4A2B0F),
                                        ),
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
                ),
                  ],
                        ),
                      ),
                    ),
                  ),
                ),
                // ─── GERİ BUTONU ───
                Positioned(
                  top: 6,
                  left: 10,
                  child: MagicIconButton.back(onTap: () => Navigator.of(context).pop()),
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
    if (_navigating) return;
    // Popup kapanınca girilen metni döndürür (Vazgeç'te null).
    final text = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _CustomOptionDialog(isFirstStep: _isFirstStep),
    );

    // Yeni sayfayı kapanmış popup'ın değil, bu ekranın context'iyle açıyoruz.
    if (text == null || !mounted || _navigating) return;
    _navigating = true;
    try {
      await _goNext(text, custom: true);
    } finally {
      _navigating = false;
    }
  }
}

/// "Kendi ... Yarat" popup'ının içeriği.
///
/// Metin kutusunun controller'ını kendisi yönetir: controller, popup'ın kapanış
/// animasyonu BİTTİKTEN sonra (widget kaldırılırken) dispose edilir. Eskiden
/// `showDialog` döner dönmez dispose ediliyordu; kapanış animasyonu sürerken
/// TextField hâlâ kullandığı için debug modda "used after being disposed"
/// hatası verebiliyordu.
class _CustomOptionDialog extends StatefulWidget {
  final bool isFirstStep;

  const _CustomOptionDialog({required this.isFirstStep});

  @override
  State<_CustomOptionDialog> createState() => _CustomOptionDialogState();
}

class _CustomOptionDialogState extends State<_CustomOptionDialog> {
  final _controller = TextEditingController();

  /// Yazılan sözcük çocuğa uygun değildi: kutu temizlenir ve içinde uyarı görünür
  /// (pencere açık kalır). Yeniden yazmaya başlayınca uyarı kalkar.
  bool _rejected = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_clearRejection);
  }

  @override
  void dispose() {
    _controller.removeListener(_clearRejection);
    _controller.dispose();
    super.dispose();
  }

  void _clearRejection() {
    if (_rejected && _controller.text.isNotEmpty) setState(() => _rejected = false);
  }

  void _submit() {
    final value = _controller.text.trim();
    if (value.isEmpty) return;
    // Küfür ve uygunsuz sözcükler masala gitmez (sunucu da aynı listeyle ikinci kez denetler).
    if (ContentFilter.isBlocked(value)) {
      _controller.clear();
      setState(() => _rejected = true);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final isFirstStep = widget.isFirstStep;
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
                        left: 4, // Sağa fazla kaymıştı, hafifçe sola çekildi
                        right: 0,
                        child: Text(
                          'Masal Dünyam',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.berkshireSwash(
                            color: const Color(0xFF5D3A1A),
                            fontSize: isFirstStep ? 15 : 18,
                            fontWeight: isFirstStep ? FontWeight.w600 : FontWeight.bold,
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
                              controller: _controller,
                              maxLength: 30,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ\s]')),
                              ],
                              textAlign: TextAlign.center,
                              onSubmitted: (_) => _submit(),
                              decoration: InputDecoration(
                                counterText: '',
                                // Yazılan seçenek yapay zekâya gider: soyad, adres, okul gibi kişisel bilgi
                                // yazılmasın (gizlilik politikası ve kullanım koşullarında da yazıyor).
                                hintText: _rejected ? 'Bu kelime olmaz' : 'Kişisel bilgi yazmayın',
                                hintStyle: GoogleFonts.fredoka(
                                  color: _rejected ? const Color(0xFFB3261E) : const Color(0x995D3A1A),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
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
                      // Onay Butonu (Yeşil, sağ alt). Metin boşken soluk görünür:
                      // eskiden boşken basınca hiçbir şey olmuyordu ve nedeni anlaşılmıyordu.
                      Positioned(
                        top: h * 0.74, // Butonun tam ortasına oturması için düzeltildi
                        right: w * 0.25,
                        width: w * 0.25,
                        height: h * 0.12,
                        child: BouncingButton(
                          onTap: _submit,
                          child: Container(
                            color: Colors.transparent,
                            alignment: Alignment.center,
                            child: ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _controller,
                              // Boşken hafif soluk ("henüz eklenemez") ama okunur kalır; 0.45'te
                              // yeşil butonun içinde kayboluyordu.
                              builder: (context, value, child) => Opacity(
                                opacity: value.text.trim().isEmpty ? 0.75 : 1.0,
                                child: child,
                              ),
                              child: Text(
                                'Ekle',
                                textAlign: TextAlign.center,
                                style: GoogleFonts.berkshireSwash(
                                  color: const Color(0xFFFFE492),
                                  fontSize: isFirstStep ? 16 : 15,
                                  fontWeight: isFirstStep ? FontWeight.w600 : FontWeight.bold,
                                  // Koyu yeşil gölge: açık sarı yazı butonun parlak yeşilinden ayrılsın.
                                  shadows: const [
                                    Shadow(color: Color(0xFF0F3D1A), offset: Offset(0, 1.5), blurRadius: 2),
                                    Shadow(color: Color(0x990F3D1A), blurRadius: 4),
                                  ],
                                ),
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
  }
}
