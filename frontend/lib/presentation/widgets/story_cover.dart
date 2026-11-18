import 'package:flutter/material.dart';

/// Masal kapağı çerçevesi (kütüphane kartı, kaydetme ekranı).
///
/// Masal resimsizse (`image == null`; ör. resim üretimi kapalıyken) boş bir
/// kare yerine kitap simgeli şirin bir yer tutucu gösterir.
class StoryCoverFrame extends StatelessWidget {
  final ImageProvider? image;
  final double borderRadius;
  final double borderWidth;
  final double placeholderIconSize;
  final List<BoxShadow> boxShadow;

  const StoryCoverFrame({
    super.key,
    required this.image,
    this.borderRadius = 16,
    this.borderWidth = 3,
    this.placeholderIconSize = 44,
    this.boxShadow = const [
      BoxShadow(color: Color(0x8C5C3A14), blurRadius: 12, offset: Offset(0, 8)),
    ],
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = image != null;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: const Color(0xFFD9B45C), width: borderWidth),
        boxShadow: boxShadow,
        gradient: hasImage
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFFFF3D6), Color(0xFFFFE0A3)],
              ),
        image: hasImage ? DecorationImage(image: image!, fit: BoxFit.cover) : null,
      ),
      child: hasImage
          ? null
          : Center(
              child: Icon(
                Icons.auto_stories_rounded,
                size: placeholderIconSize,
                color: const Color(0xFFB8860B).withValues(alpha: 0.7),
              ),
            ),
    );
  }
}
