import 'package:flutter/material.dart';

import '../../utils/sound_helper.dart';

export '../../utils/sound_helper.dart' show ButtonSound;

class BouncingButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Ekran okuyucular (TalkBack/VoiceOver) için buton adı. İçinde yazı olan
  /// butonlarda gerekmez (yazı otomatik okunur); sadece simgeli butonlarda
  /// (geri, ileri, +, − gibi) verilmeli.
  final String? semanticLabel;

  /// Basınca çalan ses: tahta görselli butonlarda [ButtonSound.wood], gümüş tabelada
  /// [ButtonSound.metal]; diğer butonlar sessizdir.
  final ButtonSound sound;

  const BouncingButton({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.semanticLabel,
    this.sound = ButtonSound.none,
  });

  @override
  State<BouncingButton> createState() => _BouncingButtonState();
}

class _BouncingButtonState extends State<BouncingButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    // 100 milisaniyelik süper hızlı bir basılma efekti
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
    );
    // Boyutu %100'den %90'a küçülten animasyon
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.90).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    _controller.forward(); // Butona basılınca küçült
  }

  void _onTapUp(TapUpDetails details) {
    _controller.reverse(); // Bırakınca orijinal boyuta dön
    SoundHelper.playButton(widget.sound);
    widget.onTap(); // Gerçek tıklama işlemini tetikle
  }

  void _onTapCancel() {
    _controller.reverse(); // Tıklamadan iptal edilirse (parmak dışarı kayarsa) geri dön
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: GestureDetector(
        onTapDown: _onTapDown,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        onLongPress: widget.onLongPress,
        child: ScaleTransition(
          scale: _scaleAnimation,
          child: widget.child,
        ),
      ),
    );
  }
}
