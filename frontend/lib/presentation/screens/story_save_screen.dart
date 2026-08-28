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
            top: 40,
            left: 16,
            child: IconButton(
              icon: const Icon(Icons.close, size: 32, color: Color(0xFF5C3A16)),
              onPressed: () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const SplashScreen()),
                  (Route<dynamic> route) => false,
                );
              },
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
                      image: const DecorationImage(
                        image: AssetImage('assets/images/space_adventure.jpg'), // Örnek kapak
                        fit: BoxFit.cover,
                      ),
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
                  
                  // Butonları Stack içine alarak aralarındaki mesafeyi kusursuz ayarlıyoruz
                  SizedBox(
                    height: 180, // İki butonun sığacağı toplam alan (butonlar büyüdüğü için alanı artırdık)
                    child: Stack(
                      alignment: Alignment.topCenter,
                      clipBehavior: Clip.none,
                      children: [
                        // Kaydet Butonu
                        Positioned(
                          top: 0,
                          child: BouncingButton(
                            onTap: () {
                              // Kaydetme işlemi
                            },
                            child: _buildWoodButton('Masalı Kaydet', w * 1.05), // Butonu resimle aynı hizaya gelmesi için daha da büyüttük
                          ),
                        ),
                        
                        // Kaydetme Butonu
                        Positioned(
                          top: 80, // İlk butonun hemen altına (Buton büyüdüğü için aralığı biraz açtık)
                          child: BouncingButton(
                            onTap: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(builder: (context) => const SplashScreen()),
                                (Route<dynamic> route) => false,
                              );
                            },
                            child: _buildWoodButton('Kaydetme', w * 1.05), // Butonu resimle aynı hizaya gelmesi için daha da büyüttük
                          ),
                        ),
                      ],
                    ),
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
