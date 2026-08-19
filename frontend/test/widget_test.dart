import 'package:flutter_test/flutter_test.dart';
import 'package:benim_masalim/main.dart';

void main() {
  testWidgets('Uygulama başlatma testi', (WidgetTester tester) async {
    await tester.pumpWidget(const BenimMasalimApp());
    expect(find.byType(BenimMasalimApp), findsOneWidget);
  });
}
