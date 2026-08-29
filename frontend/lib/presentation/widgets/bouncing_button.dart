import 'package:flutter/material.dart';
import '../../utils/sound_helper.dart';

class BouncingButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const BouncingButton({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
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
    SoundHelper.playClick(); // Tok tahta sesi çıkar
    _controller.forward(); // Butona basılınca küçült
  }

  void _onTapUp(TapUpDetails details) {
    _controller.reverse(); // Bırakınca orijinal boyuta dön
    widget.onTap(); // Gerçek tıklama işlemini tetikle
  }

  void _onTapCancel() {
    _controller.reverse(); // Tıklamadan iptal edilirse (parmak dışarı kayarsa) geri dön
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onLongPress: widget.onLongPress != null ? () {
        SoundHelper.playClick();
        widget.onLongPress!();
      } : null,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: widget.child,
      ),
    );
  }
}
