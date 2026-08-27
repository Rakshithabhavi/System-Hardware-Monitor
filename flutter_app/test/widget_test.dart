import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_app/main.dart';

void main() {
  testWidgets('Hardware monitor app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const HardwareMonitorApp());

    expect(find.text('System Hardware Monitor'), findsOneWidget);
  });
}