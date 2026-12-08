import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scroll_edge_fade/scroll_edge_fade.dart';

Widget _list({
  int count = 50,
  bool reverse = false,
  Axis axis = Axis.vertical,
  ScrollController? controller,
}) {
  return ListView(
    controller: controller,
    reverse: reverse,
    scrollDirection: axis,
    children: [
      for (var i = 0; i < count; i++) SizedBox(width: 50, height: 50),
    ],
  );
}

Widget _app(Widget home, {ScrollBehavior? behavior}) => MaterialApp(
      scrollBehavior: behavior,
      home: Scaffold(body: home),
    );

ScrollEdgeFadeState _fade(WidgetTester tester) =>
    tester.state<ScrollEdgeFadeState>(find.byType(ScrollEdgeFade));

void main() {
  testWidgets('short list fades no edge', (tester) async {
    await tester.pumpWidget(_app(ScrollEdgeFade(child: _list(count: 2))));
    await tester.pumpAndSettle();
    expect(_fade(tester).fadeStart, isFalse);
    expect(_fade(tester).fadeEnd, isFalse);
  });

  testWidgets('long list fades only the end at rest, both mid-scroll',
      (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(
      _app(ScrollEdgeFade(child: _list(controller: controller))),
    );
    await tester.pumpAndSettle();
    expect(_fade(tester).fadeStart, isFalse);
    expect(_fade(tester).fadeEnd, isTrue);

    controller.jumpTo(200);
    await tester.pumpAndSettle();
    expect(_fade(tester).fadeStart, isTrue);
    expect(_fade(tester).fadeEnd, isTrue);

    controller.jumpTo(controller.position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(_fade(tester).fadeStart, isTrue);
    expect(_fade(tester).fadeEnd, isFalse);
  });

  testWidgets('reversed list fades the top at rest', (tester) async {
    await tester.pumpWidget(_app(ScrollEdgeFade(child: _list(reverse: true))));
    await tester.pumpAndSettle();
    expect(_fade(tester).fadeStart, isTrue);
    expect(_fade(tester).fadeEnd, isFalse);
  });

  testWidgets('horizontal list fades only on its own axis', (tester) async {
    await tester.pumpWidget(_app(
      ScrollEdgeFade(axis: Axis.horizontal, child: _list(axis: Axis.horizontal)),
    ));
    await tester.pumpAndSettle();
    expect(_fade(tester).fadeEnd, isTrue);

    // A vertical fade ignores a horizontal list.
    await tester.pumpWidget(_app(
      ScrollEdgeFade(key: UniqueKey(), child: _list(axis: Axis.horizontal)),
    ));
    await tester.pumpAndSettle();
    expect(_fade(tester).fadeEnd, isFalse);
  });

  testWidgets('scroll position survives a fade toggling', (tester) async {
    final controller = ScrollController();
    await tester.pumpWidget(
      _app(ScrollEdgeFade(child: _list(controller: controller))),
    );
    controller.jumpTo(300);
    await tester.pumpAndSettle();
    controller.jumpTo(0);
    await tester.pumpAndSettle();
    controller.jumpTo(150);
    await tester.pumpAndSettle();
    expect(controller.offset, 150);
  });

  group('ScrollEdgeFadeBehavior', () {
    const behavior = ScrollEdgeFadeBehavior();

    testWidgets('fades lists', (tester) async {
      await tester.pumpWidget(_app(_list(), behavior: behavior));
      await tester.pumpAndSettle();
      expect(find.byType(ScrollEdgeFade), findsOneWidget);
      expect(_fade(tester).fadeEnd, isTrue);
    });

    testWidgets('skips page views and wheel pickers', (tester) async {
      await tester.pumpWidget(_app(
        Column(children: [
          Expanded(
            child: PageView(children: const [Text('a'), Text('b')]),
          ),
          Expanded(
            child: ListWheelScrollView(
              itemExtent: 40,
              controller: FixedExtentScrollController(),
              children: [for (var i = 0; i < 10; i++) Text('$i')],
            ),
          ),
        ]),
        behavior: behavior,
      ));
      expect(find.byType(ScrollEdgeFade), findsNothing);
    });

    testWidgets('skips text fields', (tester) async {
      await tester.pumpWidget(_app(
        const TextField(maxLines: 3),
        behavior: behavior,
      ));
      expect(find.byType(ScrollEdgeFade), findsNothing);
    });
  });
}
