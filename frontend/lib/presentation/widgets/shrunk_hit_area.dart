import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Çocuğunu eskisi gibi çizer ve yerleştirir, ama dokunmayı yalnızca ortadaki
/// [hitSize] boyutlu bölge alır.
///
/// Masal rafındaki kutular 110x110'luk bir yerleşim kutusuna oturuyor, ama dar
/// ekranlarda komşu kutuların yerleşim kutuları üst üste biniyor (390 px
/// genişlikte 18 px, 320 px'te 42 px). Binen bölgede dokunma "sonra gelen"
/// kutuya gidiyordu. Dokunma alanını yerleşimden bağımsız olarak daraltınca
/// görünüm hiç değişmeden her kutu yalnızca kendi bölgesine yanıt verir.
class ShrunkHitArea extends SingleChildRenderObjectWidget {
  final Size hitSize;

  const ShrunkHitArea({super.key, required this.hitSize, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => RenderShrunkHitArea(hitSize);

  @override
  void updateRenderObject(BuildContext context, RenderShrunkHitArea renderObject) {
    renderObject.hitSize = hitSize;
  }
}

class RenderShrunkHitArea extends RenderProxyBox {
  RenderShrunkHitArea(this._hitSize);

  Size _hitSize;

  set hitSize(Size value) {
    // Sadece dokunma testini etkiler; yeniden yerleşim ya da çizim gerekmez.
    _hitSize = value;
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    final region = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: math.min(_hitSize.width, size.width),
      height: math.min(_hitSize.height, size.height),
    );
    if (!region.contains(position)) return false;
    return super.hitTest(result, position: position);
  }
}
