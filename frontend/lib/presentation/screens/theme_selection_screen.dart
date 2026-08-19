import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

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
    {'emoji': '🚀', 'name': 'Uzay Macerası', 'color': '0xFF9575CD'}, // Mor
    {'emoji': '🌲', 'name': 'Sihirli Orman', 'color': '0xFF81C784'}, // Yeşil
    {'emoji': '🌊', 'name': 'Derin Okyanus', 'color': '0xFF64B5F6'}, // Mavi
    {'emoji': '🦖', 'name': 'Dinozorlar', 'color': '0xFFFF8A65'}, // Turuncu
  ];

  String? _droppedTheme;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // ─── ARKA PLAN GRADİENT ───
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFFFFF3E0), // Sıcak krem
                    Color(0xFFFFCC80), // Tatlı turuncu
                  ],
                  stops: [0.0, 0.6],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // ─── GERİ BUTONU ───
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16, top: 16),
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
                ),
                const SizedBox(height: 8),
                
                // ─── BAŞLIK ───
                Text(
                  'Harika! Şimdi bir tema seçelim',
                  style: GoogleFonts.fredoka(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF263238),
                  ),
                ),
                Text(
                  'Temayı tutup bal kavanozuna at!',
                  style: GoogleFonts.nunito(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF546E7A),
                  ),
                ),
                
                const SizedBox(height: 30),

                // ─── AYICIK VE DRAG TARGET (BAL KAVANOZU) ───
                Expanded(
                  child: Center(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Ayıcık Görseli
                        Image.asset(
                          'assets/images/honey_bear.webp',
                          width: 350,
                          fit: BoxFit.contain,
                        ),
                        
                        // Bal Kavanozu / Kazan Hedef Bölgesi
                        Positioned(
                          bottom: 20, 
                          left: 60, // Kazan biraz solda duruyor
                          child: DragTarget<Map<String, String>>(
                            onWillAcceptWithDetails: (details) => true,
                            onAcceptWithDetails: (details) {
                              setState(() {
                                _droppedTheme = details.data['name'];
                              });
                              _showSuccessDialog(details.data);
                            },
                            builder: (context, candidateData, rejectedData) {
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: 140, // Kazanı rahatça kaplasın diye genişlettim
                                height: 140,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  // Sadece bir şey sürüklenirken parlasın, normalde tamamen görünmez olsun
                                  color: candidateData.isNotEmpty
                                      ? Colors.orange.withValues(alpha: 0.5)
                                      : Colors.transparent,
                                  border: Border.all(
                                    color: candidateData.isNotEmpty
                                        ? Colors.orange
                                        : Colors.transparent, // Eskiden yarı saydam beyazdı, şimdi şeffaf
                                    width: candidateData.isNotEmpty ? 4 : 0,
                                  ),
                                  boxShadow: candidateData.isNotEmpty
                                      ? [
                                          BoxShadow(
                                            color: Colors.orange.withValues(alpha: 0.5),
                                            blurRadius: 20,
                                            spreadRadius: 5,
                                          )
                                        ]
                                      : [],
                                ),
                                child: candidateData.isNotEmpty
                                    ? const Center(
                                        child: Icon(Icons.star_rounded,
                                            color: Colors.white, size: 50))
                                    : null,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ─── TEMA SEÇENEKLERİ (DRAGGABLE SÜRÜKLENEBİLİR KARTLAR) ───
                Container(
                  height: 140,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _themes.length,
                    itemBuilder: (context, index) {
                      final theme = _themes[index];
                      return Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Draggable<Map<String, String>>(
                          data: theme,
                          feedback: _buildThemeCard(theme, isDragging: true),
                          childWhenDragging: Opacity(
                            opacity: 0.4,
                            child: _buildThemeCard(theme),
                          ),
                          child: _buildThemeCard(theme),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 30),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeCard(Map<String, String> theme, {bool isDragging = false}) {
    final color = Color(int.parse(theme['color']!));
    return Material(
      color: Colors.transparent,
      child: Container(
        width: 100,
        height: 120,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: isDragging ? 0.6 : 0.2),
              blurRadius: isDragging ? 15 : 8,
              offset: Offset(0, isDragging ? 8 : 4),
            )
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(theme['emoji']!,
                style: TextStyle(fontSize: isDragging ? 50 : 40)),
            const SizedBox(height: 8),
            Text(
              theme['name']!,
              textAlign: TextAlign.center,
              style: GoogleFonts.nunito(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF263238),
              ),
            ),
          ],
        ),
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
              '${widget.name}, ${theme['name']} macerasına hazır mısın?',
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
}
