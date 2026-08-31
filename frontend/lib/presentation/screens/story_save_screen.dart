import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/bouncing_button.dart';
import 'global_state.dart';
import 'library_screen.dart';
import 'loading_animation_screen.dart';
import 'saved_stories.dart';
import 'story_request.dart';

class StorySaveScreen extends StatefulWidget {
  final StoryRequest request;
  final List<Map<String, dynamic>> pages;

  const StorySaveScreen({
    super.key,
    required this.request,
    required this.pages,
  });

  @override
  State<StorySaveScreen> createState() => _StorySaveScreenState();
}

class _StorySaveScreenState extends State<StorySaveScreen> {
  bool _saving = false;

  void _goHome() {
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

  Future<void> _saveAndGoToLibrary() async {
    if (_saving) return;
    setState(() => _saving = true);

    final story = SavedStory(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      childName: widget.request.name,
      title: widget.request.title,
      pages: widget.pages
          .map((p) => SavedStoryPage(
                page: p['page'] as int,
                text: p['text'] as String,
                imagePath: p['imagePath'] as String,
              ))
          .toList(),
      createdAt: DateTime.now(),
    );

    await SavedStoriesStore.save(story);

    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LibraryScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final coverPath = widget.pages.isNotEmpty ? widget.pages.first['imagePath'] as String : null;

    return Scaffold(
      body: Stack(
        children: [
          // Arka Plan (Bulutlu arkaplan)
          Positioned.fill(
            child: Image.asset(
              'assets/images/arkaplan_iki_bulut.jpg',
              fit: BoxFit.cover,
            ),
          ),

          // Kapatma Butonu -> kaydetmeden Ana Sayfa'ya dön
          Positioned(
            top: 40,
            left: 16,
            child: BouncingButton(
              onTap: _saving ? () {} : _goHome,
              child: const Padding(
                padding: EdgeInsets.all(12.0),
                child: Icon(Icons.close, size: 32, color: Color(0xFF5C3A16)),
              ),
            ),
          ),

          // Ana İçerik
          SafeArea(
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Tüm içeriği yukarı taşımak için üstteki boşluğu sildik ve alta boşluk ekleyeceğiz
                  Text(
                    "Masalın Sonu!",
                    style: GoogleFonts.cinzel(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF5C3A16),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Bu harika macerayı kaydetmek ister misin?",
                    style: GoogleFonts.ebGaramond(
                      fontSize: 18,
                      color: const Color(0xFF5C3A16),
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 40),

                  // Kapak Resmi
                  Container(
                    width: w * 0.70,
                    height: w * 0.70,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFDF8EE),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: const Color(0xFFD9B45C), width: 4),
                      image: coverPath != null
                          ? DecorationImage(
                              image: FileImage(File(coverPath)),
                              fit: BoxFit.cover,
                            )
                          : null,
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 12,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 0), // Resme olabildiğince yaklaştırmak için sıfırladık

                  // Butonları Column içine alıp aralarındaki mesafeyi ayarlıyoruz (Üst üste binip tıklamayı engellememesi için)
                  Column(
                    children: [
                      // Kaydet Butonu -> Kütüphane'ye kalıcı kaydet, Kütüphanem'e git
                      BouncingButton(
                        onTap: _saving ? () {} : _saveAndGoToLibrary,
                        child: _buildWoodButton(
                          _saving ? 'Kaydediliyor...' : 'Masalı Kaydet',
                          w * 0.85,
                        ),
                      ),
                      const SizedBox(height: 4), // Butonlar arası boşluk
                      // Kaydetme Butonu -> Ana Sayfa'ya dön
                      BouncingButton(
                        onTap: _saving ? () {} : _goHome,
                        child: _buildWoodButton('Kaydetme', w * 0.85),
                      ),
                    ],
                  ),

                  const SizedBox(height: 80), // Tüm içeriği yukarı itmek için alt kısıma görünmez bir destek koyduk
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWoodButton(String text, double width) {
    final height = width / 2.567; // Orijinal ahşap buton oranı
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        children: [
          // GÖLGE KATMANI
          Transform.translate(
            offset: const Offset(4, 6),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: 5.0, sigmaY: 5.0),
              child: Image.asset(
                'assets/images/buton_kendi_tema.png',
                width: width,
                height: height,
                fit: BoxFit.fill,
                color: Colors.black.withOpacity(0.4),
              ),
            ),
          ),
          // GERÇEK BUTON RESMİ
          Image.asset(
            'assets/images/buton_kendi_tema.png',
            width: width,
            height: height,
            fit: BoxFit.fill,
          ),
          // İKON VE YAZI
          Align(
            alignment: Alignment.center,
            child: Padding(
              padding: EdgeInsets.only(top: height * 0.1), // Hafif aşağı ittik, ahşap bordürlerden kurtarmak için
              child: Transform.translate(
                offset: const Offset(2, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.ebGaramond(
                        fontSize: 24, // Yazıyı büyüttük
                        fontWeight: FontWeight.w900,
                        color: const Color(0xFF4A2B0F),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
