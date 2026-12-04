import 'package:employeeos/view/dashboard/presentation/widgets/tasks_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host() {
  final theme = ThemeData();
  return MaterialApp(
    theme: theme,
    home: Scaffold(
      body: SingleChildScrollView(
        child: TasksList(theme: theme, maxHeight: 2000),
      ),
    ),
  );
}

void main() {

  testWidgets('checking two tasks quickly removes exactly those two',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host());

    await tester.tap(find.byType(Checkbox).at(0));
    await tester.pump();
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('3 Pending Tasks'), findsOneWidget);
    expect(find.text('Complete the report'), findsNothing);
    expect(find.text('Team meeting at 3 PM'), findsNothing);
    expect(find.text('Reply to client emails'), findsOneWidget);
  });

  testWidgets('disposing before delayed removal does not throw',
      (tester) async {
    await tester.pumpWidget(_host());
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
