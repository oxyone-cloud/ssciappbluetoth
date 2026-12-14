import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ssciappbluetoth/main.dart';

void main() {
  testWidgets('BleScannerPage se charge sans erreur', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: BleScannerPage(enableBle: false)),
    );
    expect(find.text('SSCI Bluetooth (Autonome)'), findsOneWidget);
  });
}
