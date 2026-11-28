import 'package:flutter_test/flutter_test.dart';

import 'package:offgrid_share/main.dart';

void main() {
  testWidgets('shows the app name', (tester) async {
    await tester.pumpWidget(const OffGridShareApp());
    expect(find.text('Off-Grid Share'), findsOneWidget);
  });
}
