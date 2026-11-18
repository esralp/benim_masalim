import 'dart:ui' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:benim_masalim/main.dart';

void main() {
  testWidgets('Uygulama başlatma testi', (WidgetTester tester) async {
    // Uygulama dikey telefon ekranı için tasarlandı (ör. 390x844 iPhone 14 / orta boy Android).
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const BenimMasalimApp(hasExistingProfile: false));
    expect(find.byType(BenimMasalimApp), findsOneWidget);
  });
}
