import 'package:flutter_test/flutter_test.dart';
import 'package:ssciappbluetoth/main.dart';

void main() {
  testWidgets('SsciBluetoothApp se charge sans erreur', (WidgetTester tester) async {
    await tester.pumpWidget(const SsciBluetoothApp());
    expect(find.text('SSCI Bluetooth (Autonome)'), findsOneWidget);
  });
}
