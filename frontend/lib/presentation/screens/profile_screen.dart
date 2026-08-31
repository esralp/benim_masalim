import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'splash_screen.dart'; // Yeni çocuk eklemek için
import 'loading_animation_screen.dart';
import 'global_state.dart';
import '../widgets/bouncing_button.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // ─── ARKA PLAN ───
          Positioned.fill(
            child: Image.asset(
              'assets/images/arkaplan_iki_bulut.jpg',
              fit: BoxFit.cover,
            ),
          ),
          
          SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ─── ÜST BAR (Başlık ve Ayarlar) ───
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
                    child: Row(
                      children: [
                        _buildBackButton(context),
                        const SizedBox(width: 12),
                        Text(
                          'Profiller',
                          style: GoogleFonts.fredoka(
                            fontSize: 28,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF4A2B0F),
                            shadows: [
                              const Shadow(
                                color: Colors.black26,
                                blurRadius: 2.0,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ─── PROFİLLER (Yatay Liste) ───
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 110,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        ...GlobalState.profiles.asMap().entries.map((entry) {
                          int idx = entry.key;
                          var profile = entry.value;
                          return Padding(
                            padding: const EdgeInsets.only(right: 16),
                            child: _buildProfileAvatar(
                              name: profile.name,
                              isActive: idx == GlobalState.activeProfileIndex,
                              onTap: () {
                                setState(() {
                                  GlobalState.activeProfileIndex = idx;
                                });
                                GlobalState.saveProfiles();
                              },
                              onLongPress: () => _showDeleteDialog(idx, profile.name),
                            ),
                          );
                        }),
                        _buildAddChildButton(context),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ─── İSTATİSTİK KARTLARI (Toplam ve Okunan Masal) ───
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      children: [
                        _buildStatCard(
                          icon: Icons.menu_book_rounded,
                          iconColor: const Color(0xFF4FC3F7),
                          title: 'Toplam masal',
                          value: '12',
                          valueColor: const Color(0xFF2CA3BA), // Tasarımdaki mavi sayı rengi
                        ),
                        const SizedBox(height: 16),
                        _buildStatCard(
                          icon: Icons.check_circle_rounded,
                          iconColor: const Color(0xFFFFB300),
                          title: 'Okunan masal',
                          value: '34',
                          valueColor: const Color(0xFFD89C00), // Tasarımdaki altın/hardal rengi
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // ─── BAŞARIMLAR (Achievements) ───
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Text(
                      'Başarılar',
                      style: GoogleFonts.fredoka(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF4A2B0F),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: 0.85,
                      children: [
                        _buildAchievementCard(
                          title: 'İlk İlham',
                          description: 'İlk masalını başarıyla yarattın.',
                          icon: Icons.auto_awesome_rounded,
                          color: const Color(0xFFFF8A65), // Turuncu
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Seri Yazar',
                          description: 'Peş peşe 3 masal yarattın.',
                          icon: Icons.menu_book_rounded,
                          color: const Color(0xFFFFD54F), // Sarı
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Konsept Ustası',
                          description: '5 farklı temada masal oluşturdun.',
                          icon: Icons.color_lens_rounded,
                          color: const Color(0xFFBA68C8), // Mor
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Gece Kuşu',
                          description: 'Gece saatinde masal yarattın.',
                          icon: Icons.nights_stay_rounded,
                          color: const Color(0xFF5C6BC0), // Koyu Mavi
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Karakter Mimarı',
                          description: 'Masalına yeni bir kahraman ekledin.',
                          icon: Icons.person_add_rounded,
                          color: const Color(0xFF4DB6AC), // Turkuaz
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Büyük Macera',
                          description: 'Uzun soluklu, destansı bir masal yarattın.',
                          icon: Icons.landscape_rounded,
                          color: const Color(0xFF81C784), // Yeşil
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Detay Avcısı',
                          description: 'Masal promptuna özel detaylar girdin.',
                          icon: Icons.saved_search_rounded,
                          color: const Color(0xFFE57373), // Kırmızımsı
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Tatlı Rüyalar',
                          description: 'Uyku temalı sakin bir masal oluşturdun.',
                          icon: Icons.bedtime_rounded,
                          color: const Color(0xFF9575CD), // Mor-Mavi
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'İlk Favori',
                          description: 'Bir masalı çok sevip favorilerine ekledin.',
                          icon: Icons.favorite_rounded,
                          color: const Color(0xFFF06292), // Pembe
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Kahraman Büyüyor',
                          description: 'Kendi isminle 5 masalda başrol oldun.',
                          icon: Icons.emoji_people_rounded,
                          color: const Color(0xFFA1887F), // Kahve
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Masal Saati',
                          description: 'Aynı gün içinde 2 farklı masal yarattın.',
                          icon: Icons.hourglass_bottom_rounded,
                          color: const Color(0xFF7986CB), // Çivit
                          isUnlocked: true,
                        ),
                        _buildAchievementCard(
                          title: 'Koleksiyoncu',
                          description: 'Masallarını kitaplığında biriktirmeye başladın.',
                          icon: Icons.library_books_rounded,
                          color: const Color(0xFF4DD0E1), // Turkuaz-Camgöbeği
                          isUnlocked: true,
                        ),
                      ],
                    ),
                  ),
                  
                  // Alt kısımdan boşluk
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EE), // Açık ahşap/kağıt rengi
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFEAD1B6), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: BouncingButton(
        onTap: () {
          if (Navigator.canPop(context)) {
            Navigator.of(context).pop();
          } else {
            Navigator.of(context).pushReplacement(PageRouteBuilder(
              pageBuilder: (context, a1, a2) => LoadingAnimationScreen(
                name: GlobalState.activeProfile.name,
                age: GlobalState.activeProfile.age,
                gender: GlobalState.activeProfile.gender,
              ),
              transitionsBuilder: (context, anim, a2, child) =>
                  FadeTransition(opacity: anim, child: child),
              transitionDuration: const Duration(milliseconds: 500),
            ));
          }
        },
        child: const Padding(
          padding: EdgeInsets.all(8.0),
          child: Icon(Icons.arrow_back_rounded, color: Color(0xFFD36A40), size: 28),
        ),
      ),
    );
  }



  Widget _buildProfileAvatar({required String name, required bool isActive, required VoidCallback onTap, required VoidCallback onLongPress}) {
    String firstLetter = name.isNotEmpty ? name[0].toUpperCase() : 'Ç';

    return BouncingButton(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? const Color(0xFFFFF3E0) : Colors.white,
            border: Border.all(
              color: isActive ? const Color(0xFFFF9800) : const Color(0xFFEAD1B6), 
              width: isActive ? 4 : 2,
            ),
            boxShadow: isActive ? [
              BoxShadow(color: const Color(0xFFFF9800).withOpacity(0.4), blurRadius: 12, spreadRadius: 2)
            ] : [
              const BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
            ],
          ),
          child: Stack(
            children: [
              Center(
                child: Text(
                  firstLetter,
                  style: GoogleFonts.fredoka(
                    fontSize: 36,
                    fontWeight: FontWeight.w600,
                    color: isActive ? const Color(0xFFD84315) : const Color(0xFF8D6E63),
                  ),
                ),
              ),
              if (isActive)
                Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    margin: const EdgeInsets.only(top: 2, right: 2),
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Color(0xFFFFD54F),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.star_rounded, color: Colors.white, size: 14),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          name,
          style: GoogleFonts.nunito(
            fontSize: 15,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            color: isActive ? const Color(0xFFD84315) : const Color(0xFF5D4037),
          ),
        ),
      ],
      ),
    );
  }

  Widget _buildAddChildButton(BuildContext context) {
    return BouncingButton(
      onTap: () {
        Navigator.of(context).push(PageRouteBuilder(
          pageBuilder: (context, a1, a2) => const SplashScreen(),
          transitionsBuilder: (context, anim, a2, child) =>
              FadeTransition(opacity: anim, child: child),
        ));
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.5),
              border: Border.all(color: const Color(0xFFEAD1B6), width: 2, style: BorderStyle.solid),
            ),
            child: const Center(
              child: Icon(Icons.add_rounded, size: 36, color: Color(0xFF8D6E63)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Çocuk Ekle',
            style: GoogleFonts.nunito(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF8D6E63),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard({required IconData icon, required Color iconColor, required String title, required String value, required Color valueColor}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EE), // Parşömen tonu (Orijinaldeki krem rengi hap)
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFEAD1B6), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 6, offset: Offset(0, 3)),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.15), // Açık arka plan
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 28),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.nunito(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF5D4037),
                ),
              ),
              Text(
                value,
                style: GoogleFonts.fredoka(
                  fontSize: 28,
                  fontWeight: FontWeight.w600,
                  color: valueColor, 
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAchievementCard({required String title, required String description, required IconData icon, required Color color, required bool isUnlocked}) {
    return Container(
      decoration: BoxDecoration(
        color: isUnlocked ? const Color(0xFFFFF9EE) : const Color(0xFFFAF3E8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isUnlocked ? color.withOpacity(0.5) : const Color(0xFFEAD1B6), 
          width: 2
        ),
        boxShadow: isUnlocked ? const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ] : [],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              boxShadow: isUnlocked ? [
                BoxShadow(color: color.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))
              ] : [],
            ),
            child: Icon(
              icon, 
              color: isUnlocked ? Colors.white : Colors.white70, 
              size: 28
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.nunito(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: isUnlocked ? const Color(0xFF5D4037) : const Color(0xFFA1887F),
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0),
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.nunito(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isUnlocked ? const Color(0xFF8D6E63) : const Color(0xFFBCAAA4),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(int index, String name) {
    if (GlobalState.profiles.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('En az 1 profil bulunmalıdır! Silinemez 🌟'),
        backgroundColor: const Color(0xFFE57373),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ));
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF9EE), // Parşömen rengi
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: const Color(0xFFEAD1B6), width: 4),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, 8)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE), // Açık kırmızımsı arka plan
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFFFCDD2), width: 2),
                ),
                child: const Icon(Icons.delete_outline_rounded, color: Color(0xFFE57373), size: 40),
              ),
              const SizedBox(height: 16),
              Text(
                'Profili Sil',
                style: GoogleFonts.fredoka(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF4A2B0F),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$name isimli profili silmek istediğine emin misin? Bu işlem geri alınamaz.',
                textAlign: TextAlign.center,
                style: GoogleFonts.nunito(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF5D4037),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: Color(0xFFD7CCC8), width: 2),
                        ),
                      ),
                      child: Text(
                        'İptal',
                        style: GoogleFonts.nunito(color: const Color(0xFF8D6E63), fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE57373),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        setState(() {
                          GlobalState.profiles.removeAt(index);
                          if (GlobalState.activeProfileIndex == index) {
                            GlobalState.activeProfileIndex = 0;
                          } else if (GlobalState.activeProfileIndex > index) {
                            GlobalState.activeProfileIndex -= 1;
                          }
                        });
                        GlobalState.saveProfiles();
                      },
                      child: Text(
                        'Sil',
                        style: GoogleFonts.nunito(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
