import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kanban_flow/kanban_flow.dart';

/// Two flat columns: a = [a1, a2], b = [b1].
Widget board({
  required List<KanbanMove<String, String>> moves,
  bool Function(String, String, Object)? canMove,
  KanbanDragTheme theme = const KanbanDragTheme(),
  KanbanHaptics haptics = KanbanHaptics.none,
  Duration longPressDelay = const Duration(milliseconds: 100),
}) {
  final data = {
    'a': ['a1', 'a2'],
    'b': ['b1'],
  };
  return MaterialApp(
    home: Scaffold(
      body: KanbanBoard<String, String>(
        columns: const ['a', 'b'],
        columnKey: (c) => c,
        itemKey: (i) => i,
        itemsOf: (c) => data[c]!,
        columnHeaderBuilder: (_, c) => Text(c),
        itemBuilder: (_, i) => SizedBox(height: 60, child: Text(i)),
        onMove: moves.add,
        canMove: canMove,
        theme: theme,
        haptics: haptics,
        longPressDelay: longPressDelay,
        autoScroll: null,
      ),
    ),
  );
}

/// Long-presses [item], drags it to the middle of column [toX], releases.
Future<void> dragTo(WidgetTester tester, String item, Offset to) async {
  final g = await tester.startGesture(tester.getCenter(find.text(item)));
  await tester.pump(const Duration(milliseconds: 150));
  for (var i = 1; i <= 10; i++) {
    final from = tester.getCenter(find.text(item).first);
    await g.moveTo(Offset.lerp(from, to, i / 10)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 100));
  await g.up();
  await tester.pumpAndSettle();
}

Offset columnB(WidgetTester tester) =>
    tester.getCenter(find.text('b1')) + const Offset(0, 80);

void main() {
  testWidgets('moves an item to another column', (tester) async {
    final moves = <KanbanMove<String, String>>[];
    await tester.pumpWidget(board(moves: moves));
    await dragTo(tester, 'a1', columnB(tester));
    expect(moves, hasLength(1));
    expect(moves.single.item, 'a1');
    expect(moves.single.toColumn, 'b');
    expect(moves.single.toIndex, 1);
  });

  testWidgets('canMove refusing a column keeps the item home',
      (tester) async {
    final moves = <KanbanMove<String, String>>[];
    final asked = <String>[];
    await tester.pumpWidget(board(
      moves: moves,
      canMove: (item, to, _) {
        asked.add(to);
        return to != 'b';
      },
    ));
    await dragTo(tester, 'a1', columnB(tester));
    expect(asked, contains('b'));
    expect(moves, isEmpty);
  });

  testWidgets('longPressDelay gates the lift; theme sets the ghost',
      (tester) async {
    await tester.pumpWidget(board(
      moves: [],
      longPressDelay: const Duration(milliseconds: 400),
      theme: const KanbanDragTheme(ghostOpacity: 0.31),
    ));
    bool ghostShown() => tester
        .widgetList<Opacity>(find.byType(Opacity))
        .any((o) => o.opacity == 0.31);
    final g = await tester.startGesture(tester.getCenter(find.text('a1')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ghostShown(), isFalse);
    await tester.pump(const Duration(milliseconds: 200));
    expect(ghostShown(), isTrue);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('haptics callbacks fire on lift, list change and drop',
      (tester) async {
    final events = <String>[];
    await tester.pumpWidget(board(
      moves: [],
      haptics: KanbanHaptics(
        onLift: () => events.add('lift'),
        onEnterList: () => events.add('enter'),
        onDrop: () => events.add('drop'),
      ),
    ));
    await dragTo(tester, 'a1', columnB(tester));
    expect(events, ['lift', 'enter', 'drop']);
  });
}
