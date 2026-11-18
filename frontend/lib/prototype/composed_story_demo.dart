// PROTOTİP: "Hazır görsel kütüphanesi" fikrinin denemesi.
//
// Yapay zekâ görseli üretmeden, önceden çizilmiş parçaları (arka plan,
// karakter pozları, avatar, hava efekti) üst üste koyarak her sayfa için bir
// sahne kuruyoruz. Hangi parçanın kullanılacağını gerçek sistemde Claude
// seçecek; burada örnek masalı o formatta elle yazdık (_demoStory).
//
// Çalıştırmak için:  flutter run -t lib/prototype_main.dart
// Uygulamanın geri kalanına dokunmaz; beğenilmezse lib/prototype/ ve
// lib/prototype_main.dart silinir, o kadar.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── CLAUDE'UN HER SAYFA İÇİN SEÇECEĞİ ALANLAR ───────────────────────────
// Gerçek sistemde bunlar JSON şemasında "enum" olarak verilir; Claude sadece
// elimizde görseli olan seçeneklerden birini seçebilir.

enum Kamera { genis, yakinSol, derin, aydinlik } // Arka plan resminin hangi kısmı/ne kadar yakın
enum Isik { gunduz, aksam, gece }
enum DostPoz { yok, elSalliyor, kazanKaristiriyor }
enum Duygu { merakli, saskin, cesur, mutlu, uzgun }
enum Hava { acik, kar }

class SahneSayfasi {
  final String text;
  final Kamera kamera;
  final Isik isik;
  final DostPoz dostPoz;
  final Duygu kahramanDuygu;
  final Hava hava;
  final String? dostKonusma; // Kısa konuşma balonu (isteğe bağlı)
  final bool isiltilar; // Sihirli ışıltı efekti

  const SahneSayfasi({
    required this.text,
    required this.kamera,
    required this.isik,
    required this.dostPoz,
    required this.kahramanDuygu,
    this.hava = Hava.acik,
    this.dostKonusma,
    this.isiltilar = false,
  });
}

// ─── ÖRNEK MASAL (Claude'un döndüreceği formatta) ───────────────────────
const _kahramanAdi = 'Ela';
const _kahramanAvatar = 'assets/images/avatar_kiz_cocuk.webp';
const _baslik = 'Karlı Orman Macerası';

const _demoStory = <SahneSayfasi>[
  SahneSayfasi(
    text: 'O sabah Ela pencereden baktığında bütün orman bembeyaz olmuştu. '
        'Ama bir tuhaflık vardı: ormanın her kış parıldayan sihirli ışıkları bu yıl hiç yanmamıştı. '
        'Ela atkısını sardı, botlarını giydi ve kalbi merakla küt küt atarak karlı patikaya çıktı. '
        '"Işıkları kim söndürdü acaba?" diye fısıldadı.',
    kamera: Kamera.genis,
    isik: Isik.gunduz,
    dostPoz: DostPoz.yok,
    kahramanDuygu: Duygu.merakli,
    hava: Hava.kar,
  ),
  SahneSayfasi(
    text: 'Yaşlı meşe ağacının arkasından tombul, kahverengi bir ayı çıktı ve el salladı. '
        '"Merhaba! Ben Pofuduk," dedi. "Ormanın ışıkları benim sihirli bal çorbamla yanar ama tek başıma kazanı kaynatamıyorum." '
        'Ela önce çok şaşırdı, sonra kocaman gülümsedi. '
        '"O zaman birlikte deneyelim!" dedi.',
    kamera: Kamera.yakinSol,
    isik: Isik.gunduz,
    dostPoz: DostPoz.elSalliyor,
    kahramanDuygu: Duygu.saskin,
    hava: Hava.kar,
    dostKonusma: 'Merhaba! Ben Pofuduk!',
  ),
  SahneSayfasi(
    text: 'Ormanın derinliklerine yürürken hava kararmaya ve soğumaya başladı. '
        'Pofuduk\'un patileri üşümüştü, titreyerek "Biraz dinlenelim mi?" dedi. '
        'Ela bir an durdu ve en sevdiği kırmızı atkısını çıkarıp Pofuduk\'un boynuna doladı. '
        'İçini sıcacık bir cesaret kapladı: dostunu yalnız bırakmayacaktı.',
    kamera: Kamera.derin,
    isik: Isik.aksam,
    dostPoz: DostPoz.elSalliyor,
    kahramanDuygu: Duygu.cesur,
    hava: Hava.kar,
    dostKonusma: 'Brrr... çok üşüdüm!',
  ),
  SahneSayfasi(
    text: 'Sonunda büyük kazanın başına vardılar. Pofuduk balı karıştırdı, Ela da kar tanelerini tek tek içine attı. '
        'Birden kazandan altın renkli ışıltılar yükseldi ve ormanın bütün ışıkları bir bir yandı! '
        '"Bunu tek başıma asla yapamazdım," dedi Pofuduk. '
        'Ela gülümsedi: "Dostlar birlikteyken her şey daha kolay."',
    kamera: Kamera.aydinlik,
    isik: Isik.gece,
    dostPoz: DostPoz.kazanKaristiriyor,
    kahramanDuygu: Duygu.mutlu,
    hava: Hava.kar,
    dostKonusma: 'Yaşasın, ışıklar yandı!',
    isiltilar: true,
  ),
];

// ─── GÖRSEL KÜTÜPHANESİ: seçim → hazır görsel/ayar eşlemesi ─────────────

/// Kamera: aynı arka plan resminin farklı bölgelerine farklı yakınlıkta bakmak.
/// (Gerçek kütüphanede her mekan için 3-4 ayrı arka plan çizilmesi daha iyi.)
({Alignment hizalama, double yakinlik}) _kameraAyari(Kamera k) => switch (k) {
      Kamera.genis => (hizalama: const Alignment(0, 0.1), yakinlik: 1.55),
      Kamera.yakinSol => (hizalama: const Alignment(-0.7, 0.75), yakinlik: 2.3),
      Kamera.derin => (hizalama: const Alignment(0.3, -0.6), yakinlik: 2.1),
      Kamera.aydinlik => (hizalama: const Alignment(0, -0.05), yakinlik: 2.6),
    };

Color _isikRengi(Isik i) => switch (i) {
      Isik.gunduz => Colors.transparent,
      Isik.aksam => const Color(0x55FF7A3D),
      Isik.gece => const Color(0x8C1A1446),
    };

String _duyguEmoji(Duygu d) => switch (d) {
      Duygu.merakli => '🤔',
      Duygu.saskin => '😮',
      Duygu.cesur => '💪',
      Duygu.mutlu => '😊',
      Duygu.uzgun => '🥺',
    };

String? _dostGorseli(DostPoz p) => switch (p) {
      DostPoz.yok => null,
      DostPoz.elSalliyor => 'assets/images/waving_bear.webp',
      DostPoz.kazanKaristiriyor => 'assets/images/ayicik_karistiriyor.webp',
    };

// ─── EKRAN ─────────────────────────────────────────────────────────────

class ComposedStoryDemo extends StatefulWidget {
  const ComposedStoryDemo({super.key});

  @override
  State<ComposedStoryDemo> createState() => _ComposedStoryDemoState();
}

class _ComposedStoryDemoState extends State<ComposedStoryDemo> {
  final _pageController = PageController();
  int _page = 0;
  bool _secimleriGoster = true; // Claude'un seçtiği alanları sahnenin altında göster

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDEBAF),
      body: Stack(
        children: [
          Positioned.fill(child: Image.asset('assets/images/arkaplan.jpg', fit: BoxFit.cover)),
          SafeArea(
            child: Column(
              children: [
                _ustBar(),
                Expanded(
                  child: PageView.builder(
                    controller: _pageController,
                    itemCount: _demoStory.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (context, i) => _SayfaGorunumu(
                      sayfa: _demoStory[i],
                      ilkSayfa: i == 0,
                      secimleriGoster: _secimleriGoster,
                    ),
                  ),
                ),
                _altBar(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _ustBar() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 0),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: const Color(0xFF5C3A16), borderRadius: BorderRadius.circular(12)),
              child: Text('PROTOTİP · hazır görseller',
                  style: GoogleFonts.fredoka(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Claude\'un seçimlerini göster/gizle',
              icon: Icon(_secimleriGoster ? Icons.info : Icons.info_outline, color: const Color(0xFF5C3A16)),
              onPressed: () => setState(() => _secimleriGoster = !_secimleriGoster),
            ),
          ],
        ),
      );

  Widget _altBar() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: Icon(Icons.arrow_back_ios_new, color: _page > 0 ? const Color(0xFF5C3A16) : Colors.transparent),
              onPressed: _page > 0
                  ? () => _pageController.previousPage(duration: const Duration(milliseconds: 450), curve: Curves.easeInOut)
                  : null,
            ),
            Text('Sayfa ${_page + 1} / ${_demoStory.length}',
                style: GoogleFonts.fredoka(fontSize: 18, fontWeight: FontWeight.bold, color: const Color(0xFF4A2B0F))),
            IconButton(
              icon: Icon(Icons.arrow_forward_ios,
                  color: _page < _demoStory.length - 1 ? const Color(0xFF5C3A16) : Colors.transparent),
              onPressed: _page < _demoStory.length - 1
                  ? () => _pageController.nextPage(duration: const Duration(milliseconds: 450), curve: Curves.easeInOut)
                  : null,
            ),
          ],
        ),
      );
}

class _SayfaGorunumu extends StatelessWidget {
  final SahneSayfasi sayfa;
  final bool ilkSayfa;
  final bool secimleriGoster;

  const _SayfaGorunumu({required this.sayfa, required this.ilkSayfa, required this.secimleriGoster});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (ilkSayfa)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Text(_baslik,
                style: GoogleFonts.fredoka(fontSize: 22, fontWeight: FontWeight.bold, color: const Color(0xFF5C3A16))),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: AspectRatio(aspectRatio: 1.0, child: _Sahne(sayfa: sayfa)),
        ),
        if (secimleriGoster) _SecimCipleri(sayfa: sayfa),
        Expanded(child: _MetinParsomeni(text: sayfa.text)),
      ],
    );
  }
}

/// Claude'un bu sayfa için seçtiği alanları küçük etiketler olarak gösterir.
class _SecimCipleri extends StatelessWidget {
  final SahneSayfasi sayfa;
  const _SecimCipleri({required this.sayfa});

  @override
  Widget build(BuildContext context) {
    final etiketler = [
      'kamera: ${sayfa.kamera.name}',
      'ışık: ${sayfa.isik.name}',
      'dost: ${sayfa.dostPoz.name}',
      'duygu: ${sayfa.kahramanDuygu.name}',
      'hava: ${sayfa.hava.name}',
      if (sayfa.isiltilar) 'ışıltı',
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        alignment: WrapAlignment.center,
        children: [
          for (final e in etiketler)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF5C3A16).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(e, style: GoogleFonts.fredoka(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF5C3A16))),
            ),
        ],
      ),
    );
  }
}

/// Katmanlı sahne: arka plan → ışık → zemin → karakterler → hava efekti.
class _Sahne extends StatefulWidget {
  final SahneSayfasi sayfa;
  const _Sahne({required this.sayfa});

  @override
  State<_Sahne> createState() => _SahneState();
}

class _SahneState extends State<_Sahne> with TickerProviderStateMixin {
  // Arka planın çok yavaş yakınlaşıp uzaklaşması (Ken Burns efekti)
  late final AnimationController _kamera =
      AnimationController(vsync: this, duration: const Duration(seconds: 9))..repeat(reverse: true);
  // Kahramanın hafifçe aşağı yukarı süzülmesi
  late final AnimationController _suzulme =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat(reverse: true);
  // Kar ve ışıltılar için sürekli akan zaman
  late final AnimationController _zaman =
      AnimationController(vsync: this, duration: const Duration(hours: 1))..forward();

  @override
  void dispose() {
    _kamera.dispose();
    _suzulme.dispose();
    _zaman.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sayfa;
    final kamera = _kameraAyari(s.kamera);
    final dost = _dostGorseli(s.dostPoz);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFD9B45C), width: 4),
        ),
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth, h = c.maxHeight;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              // 1. ARKA PLAN (mekan) + kamera
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _kamera,
                  builder: (context, child) => Transform.scale(
                    scale: kamera.yakinlik * (1.0 + 0.05 * Curves.easeInOut.transform(_kamera.value)),
                    alignment: kamera.hizalama,
                    child: child,
                  ),
                  child: Image.asset('assets/images/magical_forest.webp', fit: BoxFit.cover, alignment: kamera.hizalama),
                ),
              ),

              // 2. IŞIK (gündüz/akşam/gece tonu)
              Positioned.fill(child: AnimatedContainer(duration: const Duration(milliseconds: 600), color: _isikRengi(s.isik))),

              // 3. ZEMİN
              Positioned(left: -20, right: -20, bottom: -h * 0.04, height: h * 0.2,
                  child: Image.asset('assets/images/cimen.webp', fit: BoxFit.fill)),

              // 4a. DOST KARAKTER (seçilen poz)
              if (dost != null)
                Positioned(
                  right: -w * 0.42,
                  bottom: h * 0.02,
                  height: h * 0.62,
                  // Görseller 16:9 ve karakter ortada; genişliği buna göre veriyoruz.
                  width: h * 0.62 * 16 / 9,
                  child: Image.asset(dost, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                ),

              // 4b. DOST KONUŞMA BALONU
              if (s.dostKonusma != null)
                Positioned(
                  right: w * 0.06,
                  top: h * 0.08,
                  width: w * 0.48,
                  child: _KonusmaBalonu(text: s.dostKonusma!),
                ),

              // 4c. KAHRAMAN (çocuğun avatarı + duygu rozeti)
              Positioned(
                left: w * 0.07,
                bottom: h * 0.1,
                width: w * 0.32,
                height: w * 0.32,
                child: AnimatedBuilder(
                  animation: _suzulme,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, -5 * Curves.easeInOut.transform(_suzulme.value)),
                    child: child,
                  ),
                  child: _KahramanRozeti(duygu: s.kahramanDuygu),
                ),
              ),

              // 5. HAVA EFEKTİ ve ışıltılar
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _zaman,
                    builder: (context, _) => CustomPaint(
                      painter: _ParcacikRessami(
                        saniye: _zaman.value * 3600,
                        kar: s.hava == Hava.kar,
                        isiltilar: s.isiltilar,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _KahramanRozeti extends StatelessWidget {
  final Duygu duygu;
  const _KahramanRozeti({required this.duygu});

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 4),
              boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4))],
            ),
            child: ClipOval(child: Image.asset(_kahramanAvatar, fit: BoxFit.cover)),
          ),
        ),
        // Duygu rozeti
        Positioned(
          right: -6,
          top: -6,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 350),
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: Container(
              key: ValueKey(duygu),
              padding: const EdgeInsets.all(5),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 6)],
              ),
              child: Text(_duyguEmoji(duygu), style: const TextStyle(fontSize: 22)),
            ),
          ),
        ),
        // İsim etiketi
        Positioned(
          left: 0,
          right: 0,
          bottom: -14,
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(color: const Color(0xFFE5533D), borderRadius: BorderRadius.circular(10)),
              child: Text(_kahramanAdi,
                  style: GoogleFonts.fredoka(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
            ),
          ),
        ),
      ],
    );
  }
}

class _KonusmaBalonu extends StatelessWidget {
  final String text;
  const _KonusmaBalonu({required this.text});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: Text(text,
              textAlign: TextAlign.center,
              style: GoogleFonts.fredoka(fontSize: 13, fontWeight: FontWeight.w600, color: const Color(0xFF4A2B0F))),
        ),
        // Balonun kuyruğu (ayıya doğru)
        Padding(
          padding: const EdgeInsets.only(right: 34),
          child: CustomPaint(size: const Size(16, 10), painter: _KuyrukRessami()),
        ),
      ],
    );
  }
}

class _KuyrukRessami extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width * 0.6, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Kar taneleri ve sihirli ışıltılar. Konumlar zamana göre hesaplanır.
class _ParcacikRessami extends CustomPainter {
  final double saniye;
  final bool kar;
  final bool isiltilar;

  _ParcacikRessami({required this.saniye, required this.kar, required this.isiltilar});

  static final _rastgele = math.Random(7);
  static final _kar = List.generate(70, (_) => (
        x: _rastgele.nextDouble(),
        y: _rastgele.nextDouble(),
        hiz: 0.05 + _rastgele.nextDouble() * 0.08,
        boyut: 1.2 + _rastgele.nextDouble() * 2.6,
        faz: _rastgele.nextDouble() * math.pi * 2,
      ));
  static final _isilti = List.generate(26, (_) => (
        x: _rastgele.nextDouble(),
        y: 0.15 + _rastgele.nextDouble() * 0.6,
        faz: _rastgele.nextDouble() * math.pi * 2,
        boyut: 2 + _rastgele.nextDouble() * 3,
      ));

  @override
  void paint(Canvas canvas, Size size) {
    if (isiltilar) {
      for (final p in _isilti) {
        final parlaklik = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(saniye * 2.2 + p.faz));
        final merkez = Offset(p.x * size.width, (p.y - 0.02 * math.sin(saniye + p.faz)) * size.height);
        canvas.drawCircle(
          merkez,
          p.boyut * 3,
          Paint()
            ..color = const Color(0xFFFFD86B).withValues(alpha: 0.35 * parlaklik)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
        canvas.drawCircle(merkez, p.boyut * 0.6, Paint()..color = Colors.white.withValues(alpha: parlaklik));
      }
    }
    if (kar) {
      final boya = Paint()..color = Colors.white.withValues(alpha: 0.9);
      for (final p in _kar) {
        final y = ((p.y + saniye * p.hiz) % 1.0) * size.height;
        final x = (p.x + 0.015 * math.sin(saniye * 1.3 + p.faz)) * size.width;
        canvas.drawCircle(Offset(x, y), p.boyut, boya);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ParcacikRessami old) => true;
}

/// Masal metni: parşömen üzerinde, çocuğun adı renkli.
class _MetinParsomeni extends StatelessWidget {
  final String text;
  const _MetinParsomeni({required this.text});

  @override
  Widget build(BuildContext context) {
    final temel = GoogleFonts.fredoka(fontSize: 17, fontWeight: FontWeight.w600, height: 1.45, color: const Color(0xFF3E2723));
    final parcalar = text.split(_kahramanAdi);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/images/parsomen_yirtik.webp'),
          fit: BoxFit.fill,
          colorFilter: ColorFilter.mode(Color(0x3DFFD98A), BlendMode.srcATop),
        ),
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 30, 18, 24),
        child: Text.rich(
          TextSpan(style: temel, children: [
            for (var i = 0; i < parcalar.length; i++) ...[
              TextSpan(text: parcalar[i]),
              if (i < parcalar.length - 1)
                TextSpan(text: _kahramanAdi, style: temel.copyWith(color: const Color(0xFFE5533D), fontWeight: FontWeight.bold)),
            ],
          ]),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}
