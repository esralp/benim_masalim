import 'dart:io';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'global_state.dart';
import 'saved_stories.dart';
import 'story_reading_screen.dart';
import 'story_request.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  static const double _captionHeight = 34; // Fotoğrafın altındaki isim alanı için sabit yükseklik

  late Future<List<SavedStory>> _storiesFuture;

  @override
  void initState() {
    super.initState();
    _storiesFuture = SavedStoriesStore.loadForChild(GlobalState.activeProfile.name);
  }

  void _openStory(SavedStory story) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StoryReadingScreen(
          isSavedStory: true,
          request: StoryRequest(
            name: story.childName,
            age: GlobalState.activeProfile.age,
            gender: GlobalState.activeProfile.gender,
          ),
          pages: story.pages
              .map((p) => {'page': p.page, 'text': p.text, 'imagePath': p.imagePath})
              .toList(),
        ),
      ),
    );
  }

  Widget _buildStoryCard(SavedStory story) {
    return GestureDetector(
      onTap: () => _openStory(story),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Fotoğraflar her zaman kare
          AspectRatio(
            aspectRatio: 1,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFD9B45C), width: 3),
                boxShadow: const [
                  BoxShadow(color: Color(0x8C5C3A14), blurRadius: 12, offset: Offset(0, 8)),
                ],
                image: story.coverImagePath.isNotEmpty
                    ? DecorationImage(
                        image: FileImage(File(story.coverImagePath)),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: _captionHeight,
            child: Text(
              story.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.berkshireSwash(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: const Color(0xFF5C3A16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBanner(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    return Stack(
      alignment: Alignment.center,
      children: [
        // ─── GÖLGE KATMANI ───
        Transform.translate(
          offset: const Offset(0, 9),
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 11.0, sigmaY: 11.0),
            child: Image.asset(
              'assets/images/masal_resim_1.png',
              width: w * 0.78,
              fit: BoxFit.contain,
              color: const Color(0x8C5C3A14),
              colorBlendMode: BlendMode.srcIn,
            ),
          ),
        ),
        // ─── GERÇEK PLAKA RESMİ ───
        Image.asset(
          'assets/images/masal_resim_1.png',
          width: w * 0.78,
          fit: BoxFit.contain,
        ),
        Text(
          'Kütüphanem',
          style: GoogleFonts.berkshireSwash(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF4A2B0F),
            shadows: [
              const Shadow(
                color: Colors.black26,
                blurRadius: 3.0,
                offset: Offset(0, 2),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Grid hücresinin oranını, fotoğraf tam kare kalacak şekilde ekran genişliğine göre hesaplıyoruz
    const gridHorizontalPadding = 24.0;
    const gridCrossSpacing = 16.0;
    final screenWidth = MediaQuery.of(context).size.width;
    final cellWidth = (screenWidth - gridHorizontalPadding * 2 - gridCrossSpacing) / 2;
    final cardAspectRatio = cellWidth / (cellWidth + 6 + _captionHeight);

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
            child: Column(
              children: [
                const SizedBox(height: 10),
                _buildBanner(context),
                Expanded(
                  child: FutureBuilder<List<SavedStory>>(
                    future: _storiesFuture,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final stories = snapshot.data ?? [];
                      if (stories.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 32),
                            child: Text(
                              'Henüz kaydedilmiş bir masalın yok.\nBir macera yarat, burada saklayalım!',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.berkshireSwash(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF5C3A16),
                              ),
                            ),
                          ),
                        );
                      }
                      return GridView.builder(
                        padding: const EdgeInsets.fromLTRB(
                            gridHorizontalPadding, 16, gridHorizontalPadding, 24),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2, // Her satırda en fazla 2 masal
                          mainAxisSpacing: 20,
                          crossAxisSpacing: gridCrossSpacing,
                          childAspectRatio: cardAspectRatio,
                        ),
                        itemCount: stories.length,
                        itemBuilder: (context, index) {
                          return _buildStoryCard(stories[index]);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // ─── GERİ BUTONU ───
          Positioned(
            top: 16,
            left: 0, // Kütüphanem yazısıyla iç içe girmesin diye iyice sola yaslandı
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
    );
  }
}
