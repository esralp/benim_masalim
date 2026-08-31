import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../widgets/bouncing_button.dart';
import 'splash_screen.dart';

class StorySaveScreen extends StatelessWidget {
  const StorySaveScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    final w = MediaQuery.of(context).size.width;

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
          
          // Kapatma Butonu
          Positioned(
            top: 16,
            left: 0,
            child: SafeArea(
              child: IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.chevron_left, color: Colors.black, size: 34),
                onPressed: () {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (context) => const SplashScreen()),
                    (Route<dynamic> route) => false,
                  );
                },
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
                    style: GoogleFonts.berkshireSwash(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: const Color(0xFF5C3A16),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    "Bu harika macerayı kaydetmek ister misin?",
                    style: GoogleFonts.berkshireSwash(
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
                      image: const DecorationImage(
                        image: AssetImage('assets/images/space_adventure.jpg'), // Örnek kapak
                        fit: BoxFit.cover,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x8C5C3A14),
                          blurRadius: 16,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 0), // Resme olabildiğince yaklaştırmak için sıfırladık
                  
                  // Butonları Column içine alıp aralarındaki mesafeyi ayarlıyoruz
                  Column(
                    children: [
                      // Kaydet Butonu
                      BouncingButton(
                        onTap: () {
                          // Kaydetme işlemi
                        },
                        child: _buildWoodButton('Masalı Kaydet', w * 1.15), // Boyutu büyüttük (0.95 -> 1.15)
                      ),
                      const SizedBox(height: 2), // Kırpılmış hitbox sayesinde bu boşluk butonları görsel olarak birbirine tam yaklaştıracak
                      // Kaydetme Butonu
                      BouncingButton(
                        onTap: () {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (context) => const SplashScreen()),
                            (Route<dynamic> route) => false,
                          );
                        },
                        child: _buildWoodButton('Kaydetme', w * 1.15),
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
    // Sadece sağa-sola genişlemesi için yüksekliği sabitliyoruz
    const originalHeight = 120.0; // En olarak kalınlaştırdık (84 -> 120)
    const tightHeight = 60.0; // Hitbox'ı iyice daralttık ki birbirlerine çok yakın dursunlar

    return SizedBox(
      width: width,
      height: tightHeight,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Positioned(
            width: width,
            height: originalHeight,
            child: Stack(
              children: [
                // GÖLGE KATMANI
                Transform.translate(
                  offset: const Offset(0, 9),
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 9.0, sigmaY: 9.0),
                    child: Image.asset(
                      'assets/images/buton_kendi_tema.png',
                      width: width,
                      height: originalHeight,
                      fit: BoxFit.fill,
                      color: const Color(0x8C5C3A14),
                      colorBlendMode: BlendMode.srcIn,
                    ),
                  ),
                ),
                // GERÇEK BUTON RESMİ
                Image.asset(
                  'assets/images/buton_kendi_tema.png',
                  width: width,
                  height: originalHeight,
                  fit: BoxFit.fill,
                ),
                // İKON VE YAZI
                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6.0), // Hafif aşağı ittik
                    child: Transform.translate(
                      offset: const Offset(2, 0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            text,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.berkshireSwash(
                              fontSize: 26, // Yazıyı butonla orantılı olarak büyüttük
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
          ),
        ],
      ),
    );
  }
}
