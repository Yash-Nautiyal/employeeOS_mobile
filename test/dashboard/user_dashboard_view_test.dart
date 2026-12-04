import 'package:employeeos/view/dashboard/presentation/pages/user_dashboard_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _render(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size),
      child: const MaterialApp(home: Scaffold(body: UserDashboardView())),
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets('renders on phone portrait', (tester) async {
    await _render(tester, const Size(390, 844));
    expect(tester.takeException(), isNull);
    expect(find.text('New Users'), findsOneWidget);
    expect(find.text("Today's Tasks"), findsOneWidget);
  });

  testWidgets('renders on tablet landscape', (tester) async {
    await _render(tester, const Size(1280, 800));
    expect(tester.takeException(), isNull);
    expect(find.text('Notifications'), findsOneWidget);
  });
}
