import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/core/common/components/dropdown/custom_dropdown.dart';

void main() {
  testWidgets('search with no match says so; a match hides it',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: CustomDropdown(
          theme: ThemeData.dark(),
          label: 'Pick',
          isSearchable: true,
          onChange: (_) {},
          noMatchText: (q) => "No people match '$q'",
          items: const [
            DropdownMenuItem(value: 'Ann', child: Text('Ann')),
            DropdownMenuItem(value: 'Bob', child: Text('Bob')),
          ],
        ),
      ),
    ));
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'zz');
    await tester.pumpAndSettle();
    expect(find.text("No people match 'zz'"), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'an');
    await tester.pumpAndSettle();
    expect(find.textContaining('No people match'), findsNothing);
    expect(find.text('Ann'), findsOneWidget);
  });
}
