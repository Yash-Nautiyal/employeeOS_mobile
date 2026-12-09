import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/view/chat/presentation/index.dart';

Widget _app(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('category pill slides to the picked tab and settles',
      (tester) async {
    var selected = ChatListTab.all;
    await tester.pumpWidget(StatefulBuilder(
      builder: (context, setState) => _app(ChatCategoryBar(
        selected: selected,
        unreadChats: 2,
        onSelected: (tab) => setState(() => selected = tab),
      )),
    ));
    expect(find.text('All'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Groups'));
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-slide both labels can be on screen; the new one is there.
    expect(find.text('Groups'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('All'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a pressed row shrinks and springs back', (tester) async {
    await tester.pumpWidget(_app(ChatConversationTile(
      title: 'Ann',
      avatarUrls: const [],
      onTap: () {},
    )));
    double scale() =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    final press = await tester.startGesture(tester.getCenter(find.text('Ann')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(scale(), lessThan(1));

    await press.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
  });
}
