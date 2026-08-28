import 'dart:ui'; // ImageFilter iÃ§in eklendi
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/parchment_banner.dart';
import '../widgets/bouncing_button.dart';
import '../widgets/magic_trail_overlay.dart';
import 'location_selection_screen.dart'; // YENÄ° EKLENDÄ°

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
    {'emoji': 'ğŸ§œâ€â™€ï¸', 'name': 'SualtÄ±', 'color': '0xFF64B5F6'},
    {'emoji': 'ğŸ°', 'name': 'Åato', 'color': '0xFFBA68C8'},
    {'emoji': 'ğŸŒ·', 'name': 'BahÃ§e', 'color': '0xFFF06292'},
    {'emoji': 'ğŸ‰', 'name': 'Ejderha', 'color': '0xFFFF8A65'},
    {'emoji': 'ğŸ—¼', 'name': 'Kule', 'color': '0xFF4DB6AC'},
    {'emoji': 'ğŸ¦‰', 'name': 'Hayvanlar', 'color': '0xFFFFD54F'},
  ];

  String? _droppedTheme;
  bool _isGlobalDragging = false; // KullanÄ±cÄ±nÄ±n ÅŸu an bir temayÄ± sÃ¼rÃ¼kleyip sÃ¼rÃ¼klemediÄŸini takip eder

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
              style: GoogleFonts.fredoka(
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
    // Sadece Ã‡erÃ§eve, Tabela ve YazÄ± (110x110 sabit raf kutusu Ã¼zerine oturtulur)
    Widget itemWidget = (_droppedTheme != null && theme['name'] != null && _droppedTheme == theme['name']) ? const SizedBox(width: 110, height: 110) : SizedBox(
      width: 110, // RafÄ±n FractionalOffset deÄŸerlerini bozmamak iÃ§in zorunlu 110!
      height: 110, 
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // 1. DIÅ Ã‡ERÃ‡EVE VE Ä°Ã‡ RESÄ°M GRUBU
          Positioned(
            top: -40,    // YukarÄ± taÅŸÄ±r
            bottom: -30, // AÅŸaÄŸÄ± taÅŸÄ±r
            left: -30,   // Sola taÅŸÄ±r
            right: -30,  // SaÄŸa taÅŸÄ±r
            child: Stack(
              alignment: Alignment.center, 
              children: [
                // 1.1 Ä°Ã‡ERÄ°K RESMÄ° (Orman resmi vb.)
                if (theme.containsKey('image'))
                  Positioned(
                    top: 55,    // Resmin boyutunu hafif bÃ¼yÃ¼ttÃ¼k deliÄŸi doldursun diye
                    bottom: 55, 
                    left: 50,   
                    right: 50,  
                    child: ClipOval(
                      child: Transform.scale(
                        scale: 1.5, // GÄ°ZLÄ° SÄ°LAH: Resmin iÃ§indeki beyaz sÄ±nÄ±rÄ± kÄ±rpÄ±p dÄ±ÅŸarÄ± atar!
                        child: Image.asset(
                          theme['image']!,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ),
                  
                // 1.2 DÄ±ÅŸ Ã‡erÃ§eve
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
                
                // 2.2 TabelanÄ±n Ä°Ã§indeki YazÄ±
                if (theme.containsKey('image'))
                  Positioned(
                    top: 135,
                    left: 95,  // KaÄŸÄ±dÄ±n dÃ¼z alanÄ±na %100 hapsetmek iÃ§in Ã§ok daha daraltÄ±ldÄ±
                    right: 95, 
                    child: FittedBox(
                      fit: BoxFit.scaleDown, 
                      child: Text(
                        theme['name']!,
                        textAlign: TextAlign.center,
                        maxLines: 1, 
                        style: GoogleFonts.nunito(
                          fontSize: 12, // Font boyutu ufaltÄ±ldÄ±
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
        onTap: () {
          setState(() {
            _droppedTheme = theme['name'];
          });
          print("${theme['name']} seÃ§ildi!");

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
                                  transitionDuration: const Duration(milliseconds: 500),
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
      backgroundColor: const Color(0xFFFDEBAF), // BeyazlÄ±k sÄ±rÄ±tmasÄ±n diye arka planla uyumlu renk
      body: MagicTrailOverlay( 
        enabled: _isGlobalDragging, // SADECE BÄ°R ÅEY SÃœRÃœKLENÄ°RKEN AKTÄ°F OLUR
        child: SizedBox.expand( 
          child: Stack(children: [
          // â”€â”€â”€ ARKA PLAN RESMÄ° â”€â”€â”€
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
                  physics: const NeverScrollableScrollPhysics(), // SayfanÄ±n kaymasÄ±nÄ± engellemek iÃ§in eklendi
                  child: Column(
                    children: [
                      // â”€â”€â”€ BAÅLIK (PARÅÃ–MEN) â”€â”€â”€
                    const SizedBox(height: 10), // EkranÄ±n en Ã¼stÃ¼nden Ã§ok az boÅŸluk
                    _buildProgressIndicator(7, 0), // 7 sayfa var, 1. sayfadayÄ±z (index 0)
                    const ParchmentBanner(
                      title: 'TemanÄ± SeÃ§!',
                      subtitle: 'Hadi, ayÄ±cÄ±ÄŸÄ±n sihirli kazanÄ±na\nbir tema fÄ±rlat!',
                    ),
                
                // Banner ile raf arasÄ±na boÅŸluk ekleyerek ayÄ±cÄ±k ve kitaplÄ±ÄŸÄ± aÅŸaÄŸÄ± ittik
                const SizedBox(height: 70), 

                // â”€â”€â”€ RAF + AYICIK STACK (SayfanÄ±n Ã¼st kÄ±smÄ±nda kalacak) â”€â”€â”€
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    // 1. Raf (Arka plan) -> ArtÄ±k Stack'in boyutunu kÄ±sÄ±tlamadan kendi boyutunu belirliyor!
                    Padding(
                      padding: const EdgeInsets.only(top: 85), // AyÄ±cÄ±k hit-test alanÄ± iÃ§in 155 aÅŸaÄŸÄ± itildi
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5), // RafÄ± saÄŸdan soldan hafif boÅŸluklu bÄ±rak
                        child: Stack(
                          children: [
                            // â”€â”€â”€ GÃ–LGE KATMANI â”€â”€â”€
                            Transform.translate(
                              offset: const Offset(6, 12), // GÃ¶lge saÄŸa ve aÅŸaÄŸÄ± dÃ¼ÅŸsÃ¼n
                              child: ImageFiltered(
                                imageFilter: ImageFilter.blur(sigmaX: 8.0, sigmaY: 8.0), // YumuÅŸak gÃ¶lge
                                child: Image.asset(
                                  'assets/images/tema_kutusu.png',
                                  fit: BoxFit.contain,
                                  color: Colors.black.withOpacity(0.4), // YarÄ± saydam siyah
                                  filterQuality: FilterQuality.high, // YÃ¼ksek kaliteli render
                                ),
                              ),
                            ),
                            // â”€â”€â”€ GERÃ‡EK RAF RESMÄ° â”€â”€â”€
                            Image.asset(
                              'assets/images/tema_kutusu.png',
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high, // YÃ¼ksek kaliteli render
                            ),
                            // â”€â”€â”€ RAFLARDAKÄ° EÅYALAR â”€â”€â”€
                            Positioned.fill(
                              child: Stack(
                                children: [
                                  // 1. Raf (En Ãœst)
                                  Align(alignment: const FractionalOffset(0.16, 0.23), child: _buildThemeItem(_themes[0])),
                                  Align(alignment: const FractionalOffset(0.50, 0.23), child: _buildThemeItem(_themes[1])),
                                  Align(alignment: const FractionalOffset(0.84, 0.23), child: _buildThemeItem(_themes[2])),
                                  // 2. Raf (Orta)
                                  Align(alignment: const FractionalOffset(0.16, 0.59), child: _buildThemeItem(_themes[3])),
                                  Align(alignment: const FractionalOffset(0.50, 0.59), child: _buildThemeItem(_themes[4])),
                                  Align(alignment: const FractionalOffset(0.84, 0.59), child: _buildThemeItem(_themes[5])),
                                  // 3. Raf (En Alt) - ÃœÃ§Ã¼ncÃ¼ sÄ±ra Ã§ok Ã¼stte kaldÄ±ÄŸÄ± iÃ§in aÅŸaÄŸÄ± indirildi
                                  Align(alignment: const FractionalOffset(0.16, 0.95), child: _buildThemeItem(_themes[6])),
                                  Align(alignment: const FractionalOffset(0.50, 0.95), child: _buildThemeItem(_themes[7])),
                                  Align(alignment: const FractionalOffset(0.84, 0.95), child: _buildThemeItem(_themes[8])),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      ), // Yeni eklenen Ã¼st paddingin kapanÄ±ÅŸÄ±
                      // 2. AyÄ±cÄ±k ve Kazan (DragTarget: SÃ¼rÃ¼klenen objeleri kabul edecek)
                      Positioned(
                        top: -65, 
                        left: 0,
                        right: 0,
                        child: Center(
                          child: DragTarget<Map<String, String>>(
                            onAccept: (theme) {
                              setState(() {
                                _droppedTheme = theme['name'];
                              });
                              print("${theme['name']} kazana baÅŸarÄ±yla fÄ±rlatÄ±ldÄ±!");
                              
                              // Sonraki ekrana (Karakter SeÃ§imi) bÃ¼yÃ¼lÃ¼ bir geÃ§iÅŸ yap
                              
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
                                  transitionDuration: const Duration(milliseconds: 500),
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
                              // Ãœzerine bir tema sÃ¼rÃ¼klendiÄŸinde hafifÃ§e bÃ¼yÃ¼me animasyonu
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                transform: candidateData.isNotEmpty 
                                    ? (Matrix4.identity()..scale(1.03)) 
                                    : Matrix4.identity(),
                                transformAlignment: Alignment.bottomCenter,
                                child: Image.asset(
                                  'assets/images/ayicik_karistiriyor.gif', 
                                  width: 380,
                                  fit: BoxFit.contain, filterQuality: FilterQuality.high,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),

                // Raf ile buton arasÄ± sabit boÅŸluk kaldÄ±rÄ±ldÄ± ve Transform ile yukarÄ± Ã§ekildi
                
                // â”€â”€â”€ KENDÄ° TEMANI OLUÅTUR BUTONU â”€â”€â”€
                Transform.translate(
                  offset: const Offset(0, -60), // Butonu kitaplÄ±ÄŸa doÄŸru yukarÄ± kaydÄ±rdÄ±k
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 50), // Ä°Ã§erik boyunu uzun tutmak ve alttaki beyazlÄ±ÄŸÄ± yok etmek iÃ§in padding geri eklendi
                    child: BouncingButton(
                      onTap: () => _showCustomThemePopup(context),
                      child: Center(
                      child: SizedBox(
                        width: 400,  // Oranla bÃ¼yÃ¼tÃ¼ldÃ¼
                        height: 156, // 400 / 2.567 â‰ˆ 156
                        child: Stack(
                          children: [
                            // â”€â”€â”€ GÃ–LGE KATMANI â”€â”€â”€
                            Transform.translate(
                              offset: const Offset(4, 6), // GÃ¶lge saÄŸa ve aÅŸaÄŸÄ± dÃ¼ÅŸsÃ¼n
                              child: ImageFiltered(
                                imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0), // YumuÅŸak gÃ¶lge
                                child: Image.asset(
                                  'assets/images/buton_kendi_tema.png',
                                  width: 400,
                                  height: 156,
                                  fit: BoxFit.fill,
                                  color: Colors.black.withOpacity(0.4), // YarÄ± saydam siyah
                                ),
                              ),
                            ),
                            // â”€â”€â”€ GERÃ‡EK BUTON RESMÄ° â”€â”€â”€
                            Image.asset(
                              'assets/images/buton_kendi_tema.png',
                              width: 400,
                              height: 156,
                              fit: BoxFit.fill,
                            ),
                            Positioned(
                              top: 72,   // 156 * 0.545 - 13 â‰ˆ 72
                              left: 70,
                              right: 70,
                              child: Transform.translate(
                                offset: const Offset(2, 0), // Resimdeki asimetriyi yenip tam ortaya oturtmak iÃ§in 2 piksel saÄŸa ittik
                                child: Text(
                                  'Kendi TemanÄ± Yarat',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.ebGaramond(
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
                ), // Transform.translate kapamasÄ± eklendi
                ), // Padding'in kapamasÄ± (eksik olan buydu)
                  ],
                ),
              ),
                // â”€â”€â”€ GERÄ° BUTONU â”€â”€â”€
                Positioned(
                  left: 16,
                  top: 30,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE0B0).withValues(alpha: 0.8),
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new,
                          color: Color(0xFF263238)),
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
          // Dairesel Ä°kon KÄ±smÄ±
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
          // Tema Ä°smi
          Flexible(
            child: Text(
              theme['name']!,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: GoogleFonts.nunito(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: const Color(0xFFFFF8E1), // AhÅŸap rafta okunmasÄ± iÃ§in aÃ§Ä±k krem rengi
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
          'Harika SeÃ§im!',
          textAlign: TextAlign.center,
          style: GoogleFonts.fredoka(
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
              '${widget.name}, ${theme['name']} macerasÄ±na hazÄ±r mÄ±sÄ±n?',
              textAlign: TextAlign.center,
              style: GoogleFonts.nunito(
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
              // TODO: AsÄ±l hikaye oluÅŸturma sayfasÄ±na geÃ§iÅŸ yapÄ±lacak
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Hikaye yÃ¼kleniyor... ğŸš€'),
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
              'Maceraya BaÅŸla!',
              style: GoogleFonts.fredoka(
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
          insetPadding: EdgeInsets.zero, // Padding'i sÄ±fÄ±rladÄ±k ki bÃ¼yÃ¼yebilsin
          child: Transform.scale(
            scale: 1.35, // GÃ¶rseli %35 daha bÃ¼yÃ¼k gÃ¶steriyoruz (ÅŸeffaf boÅŸluklarÄ± telafi etmek iÃ§in)
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Arka plan gÃ¶rseli
                Image.asset(
                  'assets/images/popup_kendi_tema.png',
                  fit: BoxFit.contain,
                  width: MediaQuery.of(context).size.width * 0.95,
                ),
                // GÃ¶rselin Ã¼zerine binen gÃ¶rÃ¼nmez/ÅŸeffaf etkileÅŸim alanlarÄ±
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final h = constraints.maxHeight;
                      final w = constraints.maxWidth;
                      return Stack(
                        children: [
                          // Ãœstteki parÅŸÃ¶men Ã¼zerine yazÄ±lacak BaÅŸlÄ±k
                          Positioned(
                            top: h * 0.16, // ParÅŸÃ¶menin dikey merkezine oturtuldu
                            left: 0,
                            right: 0,
                            child: Text(
                              'Masal DÃ¼nyam', // Ãœnlem iÅŸareti kaldÄ±rÄ±ldÄ±
                              textAlign: TextAlign.center,
                              style: GoogleFonts.macondo(
                                color: const Color(0xFF5D3A1A), // Koyu parÅŸÃ¶men kahverengisi
                                fontSize: 18, // Tek satÄ±r olduÄŸu iÃ§in tekrar normal boyuta alÄ±ndÄ±
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          // Metin GiriÅŸ AlanÄ± (SarÄ± kutunun tam Ã¼stÃ¼ne)
                          Positioned(
                            top: h * 0.44, 
                            left: w * 0.28, 
                            right: w * 0.28,
                            height: h * 0.15,
                            child: Center(
                              child: TextField(
                                textAlign: TextAlign.center,
                                decoration: const InputDecoration(
                                  filled: true,
                                  fillColor: Colors.transparent, // Arka plan resmin kendi sarÄ± kutusu
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                                style: GoogleFonts.nunito(
                                  color: const Color(0xFF4A2B0F),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16, 
                                ),
                              ),
                            ),
                          ),
                          // Ä°ptal Butonu (KÄ±rmÄ±zÄ±, sol alt)
                          Positioned(
                            top: h * 0.74, // Butonun tam ortasÄ±na oturmasÄ± iÃ§in dÃ¼zeltildi
                            left: w * 0.25,
                            width: w * 0.25,
                            height: h * 0.12, 
                            child: GestureDetector(
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                color: Colors.transparent,
                                alignment: Alignment.center,
                                child: Text(
                                  'VazgeÃ§',
                                  style: GoogleFonts.macondo(
                                    color: const Color(0xFFFFE492),
                                    fontSize: 15,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // Onay Butonu (YeÅŸil, saÄŸ alt)
                          Positioned(
                            top: h * 0.74, // Butonun tam ortasÄ±na oturmasÄ± iÃ§in dÃ¼zeltildi
                            right: w * 0.25,
                            width: w * 0.25,
                            height: h * 0.12,
                            child: GestureDetector(
                              onTap: () {
                                Navigator.of(context).pop();
                                // TODO: TemayÄ± iÅŸle
                              },
                              child: Container(
                                color: Colors.transparent,
                                alignment: Alignment.center,
                                child: Text(
                                  'Ekle', // Sadece Ekle yapÄ±ldÄ±
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.macondo(
                                    color: const Color(0xFFFFE492),
                                    fontSize: 15, // Tek satÄ±r olduÄŸu iÃ§in font bÃ¼yÃ¼tÃ¼ldÃ¼
                                    fontWeight: FontWeight.bold,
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




