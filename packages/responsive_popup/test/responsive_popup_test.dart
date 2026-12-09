import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:responsive_popup/responsive_popup.dart';

const portrait = Size(390, 844);
const landscape = Size(844, 390);
const margin = 8.0;

/// One popup menu with [itemCount] rows, its button at [alignment].
class Harness extends StatelessWidget {
  const Harness({
    super.key,
    required this.controller,
    this.alignment = Alignment.center,
    this.position = PopupPosition.bottom,
    this.itemCount = 3,
    this.width = 180,
    this.onTapped,
    this.onBehindTapped,
  });

  final ResponsivePopupController controller;
  final Alignment alignment;
  final PopupPosition position;
  final int itemCount;
  final double width;
  final ValueChanged<int>? onTapped;
  final VoidCallback? onBehindTapped;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: TextButton(
              onPressed: onBehindTapped,
              child: const SizedBox.expand(),
            ),
          ),
          Align(
            alignment: alignment,
            child: ResponsivePopupMenu(
              controller: controller,
              position: position,
              width: width,
              icon: const Icon(Icons.more_vert, key: Key('anchor')),
              items: [
                for (var i = 0; i < itemCount; i++)
                  SizedBox(
                    height: 40,
                    child: PopupItem(
                      title: 'Item $i',
                      onTap: () => onTapped?.call(i),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<ResponsivePopupController> open(
  WidgetTester tester, {
  Size screen = portrait,
  Alignment alignment = Alignment.center,
  PopupPosition position = PopupPosition.bottom,
  int itemCount = 3,
  double width = 180,
  EdgeInsets padding = EdgeInsets.zero,
  EdgeInsets viewInsets = EdgeInsets.zero,
  ValueChanged<int>? onTapped,
  VoidCallback? onBehindTapped,
}) async {
  setScreen(tester, screen, padding: padding, viewInsets: viewInsets);
  final controller = ResponsivePopupController();
  await tester.pumpWidget(MaterialApp(
    home: Harness(
      controller: controller,
      alignment: alignment,
      position: position,
      itemCount: itemCount,
      width: width,
      onTapped: onTapped,
      onBehindTapped: onBehindTapped,
    ),
  ));
  await tester.tap(find.byType(IconButton));
  await tester.pumpAndSettle();
  return controller;
}

void setScreen(WidgetTester tester, Size size,
    {EdgeInsets padding = EdgeInsets.zero,
    EdgeInsets viewInsets = EdgeInsets.zero}) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = FakeViewPadding(
        left: padding.left,
        top: padding.top,
        right: padding.right,
        bottom: padding.bottom)
    ..viewInsets = FakeViewPadding(
        left: viewInsets.left,
        top: viewInsets.top,
        right: viewInsets.right,
        bottom: viewInsets.bottom);
  addTearDown(tester.view.reset);
}

Rect anchorRect(WidgetTester tester) => tester.getRect(find.byType(IconButton));

/// The area a popup may use: screen less insets less the margin.
Rect usable(Size screen, [EdgeInsets insets = EdgeInsets.zero]) =>
    insets.deflateRect(Offset.zero & screen).deflate(margin);

void expectInside(Rect rect, Rect bounds) {
  expect(rect.left, greaterThanOrEqualTo(bounds.left - 0.01), reason: '$rect');
  expect(rect.top, greaterThanOrEqualTo(bounds.top - 0.01), reason: '$rect');
  expect(rect.right, lessThanOrEqualTo(bounds.right + 0.01), reason: '$rect');
  expect(rect.bottom, lessThanOrEqualTo(bounds.bottom + 0.01), reason: '$rect');
}

/// The arrow tip points into the anchor along the edge it sits on.
void expectArrowOnAnchor(PopupPlacement p, Rect anchor) {
  final tip = p.arrowTip(10);
  switch (p.arrowSide) {
    case PopupArrowSide.top:
    case PopupArrowSide.bottom:
      expect(tip.dx, inInclusiveRange(anchor.left, anchor.right));
    case PopupArrowSide.left:
    case PopupArrowSide.right:
      expect(tip.dy, inInclusiveRange(anchor.top, anchor.bottom));
  }
}

/// Alpha of the popup's opacity layer, or null when nothing is painted.
/// The popup paints last, as an opacity layer around its scale transform.
int? popupAlpha(WidgetTester tester) => tester.layers
    .whereType<OpacityLayer>()
    .where((l) => l.firstChild is TransformLayer)
    .lastOrNull
    ?.alpha;

void main() {
  for (final screen in [portrait, landscape]) {
    final name = screen == portrait ? 'portrait' : 'landscape';

    group('$name: anchor at each edge and corner', () {
      const alignments = {
        'top left': Alignment.topLeft,
        'top': Alignment.topCenter,
        'top right': Alignment.topRight,
        'left': Alignment.centerLeft,
        'center': Alignment.center,
        'right': Alignment.centerRight,
        'bottom left': Alignment.bottomLeft,
        'bottom': Alignment.bottomCenter,
        'bottom right': Alignment.bottomRight,
      };
      for (final MapEntry(key: where, value: alignment) in alignments.entries) {
        for (final position in PopupPosition.values) {
          testWidgets('$where, ${position.name}', (tester) async {
            final c = await open(tester,
                screen: screen, alignment: alignment, position: position);
            final p = c.placement!;
            expectInside(p.rect, usable(screen));
            expectArrowOnAnchor(p, anchorRect(tester));
            // The content is where the placement says.
            expectInside(tester.getRect(find.text('Item 0')), p.rect);
          });
        }
      }
    });
  }

  testWidgets('flips above when there is no room below', (tester) async {
    final c = await open(tester, alignment: const Alignment(0, 0.9));
    expect(c.placement!.side, PopupPosition.top);
    expect(c.placement!.rect.bottom, anchorRect(tester).top - margin);
  });

  testWidgets('no room either way: clamps and scrolls', (tester) async {
    var tapped = -1;
    final c = await open(tester,
        screen: landscape, itemCount: 20, onTapped: (i) => tapped = i);
    final p = c.placement!;
    expectInside(p.rect, usable(landscape));
    expect(p.rect.height, lessThan(20 * 40));
    expectArrowOnAnchor(p, anchorRect(tester));
    // The last row is reachable by scrolling, and tapping it works.
    await tester.scrollUntilVisible(find.text('Item 19'), 100,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Item 19'));
    await tester.pumpAndSettle();
    expect(tapped, 19);
  });

  testWidgets('wider than the screen fits the screen', (tester) async {
    final c = await open(tester, width: 1000);
    expect(c.placement!.rect.width, portrait.width - 2 * margin);
    expect(tester.getSize(find.byType(PopupItem).first).width,
        lessThanOrEqualTo(portrait.width - 2 * margin));
  });

  testWidgets('taller than the screen fits the screen', (tester) async {
    final c = await open(tester, itemCount: 40);
    expectInside(c.placement!.rect, usable(portrait));
  });

  testWidgets('stays clear of the safe area', (tester) async {
    const padding = EdgeInsets.only(top: 47, bottom: 34, left: 0, right: 0);
    for (final alignment in [Alignment.topRight, Alignment.bottomLeft]) {
      final c = await open(tester,
          alignment: alignment,
          padding: padding,
          position: PopupPosition.auto,
          itemCount: 6);
      expectInside(c.placement!.rect, usable(portrait, padding));
      c.hide();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('landscape notch at the sides', (tester) async {
    const padding = EdgeInsets.symmetric(horizontal: 47);
    final c = await open(tester,
        screen: landscape, alignment: Alignment.centerLeft, padding: padding);
    expectInside(c.placement!.rect, usable(landscape, padding));
  });

  testWidgets('stays above the keyboard', (tester) async {
    const keyboard = EdgeInsets.only(bottom: 336);
    final c = await open(tester,
        alignment: const Alignment(0, -0.1),
        viewInsets: keyboard,
        itemCount: 6);
    expectInside(c.placement!.rect, usable(portrait, keyboard));
  });

  testWidgets('keyboard opening while open moves the popup', (tester) async {
    final c = await open(tester, alignment: const Alignment(0, 0.2));
    expect(c.placement!.side, PopupPosition.bottom);
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    expect(c.isShowing, isTrue);
    expectInside(c.placement!.rect,
        usable(portrait, const EdgeInsets.only(bottom: 336)));
  });

  testWidgets('rotating while open places it again', (tester) async {
    final c = await open(tester,
        alignment: Alignment.bottomRight,
        position: PopupPosition.top,
        itemCount: 8);
    tester.view.physicalSize = landscape;
    await tester.pumpAndSettle();
    expect(c.isShowing, isTrue);
    final p = c.placement!;
    expectInside(p.rect, usable(landscape));
    expectArrowOnAnchor(p, anchorRect(tester));
    expectInside(tester.getRect(find.text('Item 0')), p.rect);

    tester.view.physicalSize = portrait;
    await tester.pumpAndSettle();
    expectInside(c.placement!.rect, usable(portrait));
    expectArrowOnAnchor(c.placement!, anchorRect(tester));
  });

  group('closing is animated', () {
    Future<void> expectAnimatedClose(WidgetTester tester) async {
      // The first frame starts the clock.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final alpha = popupAlpha(tester);
      expect(alpha, isNotNull);
      expect(alpha, inExclusiveRange(0, 255));
      await tester.pumpAndSettle();
      expect(find.text('Item 0'), findsNothing);
    }

    testWidgets('tap outside, which still reaches what is under it',
        (tester) async {
      var behind = 0;
      await open(tester, onBehindTapped: () => behind++);
      await tester.tapAt(const Offset(20, 20));
      await expectAnimatedClose(tester);
      expect(behind, 1);
    });

    testWidgets('item tap', (tester) async {
      var tapped = -1;
      await open(tester, onTapped: (i) => tapped = i);
      await tester.tap(find.text('Item 1'));
      expect(tapped, 1);
      await expectAnimatedClose(tester);
    });

    testWidgets('anchor tap toggles it closed', (tester) async {
      final c = await open(tester);
      await tester.tap(find.byType(IconButton));
      expect(c.isShowing, isFalse);
      await expectAnimatedClose(tester);
    });

    testWidgets('back gesture closes the popup, not the page', (tester) async {
      setScreen(tester, portrait);
      final c = ResponsivePopupController();
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(body: Text('home')),
      ));
      nav.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => Harness(controller: c)));
      await tester.pumpAndSettle();
      c.show();
      await tester.pumpAndSettle();

      await tester.binding.handlePopRoute();
      await expectAnimatedClose(tester);
      expect(find.byType(Harness), findsOneWidget);
      // Back again now leaves the page.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(Harness), findsNothing);
    });

    testWidgets('route pop', (tester) async {
      setScreen(tester, portrait);
      final c = ResponsivePopupController();
      final nav = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: nav,
        home: const Scaffold(body: Text('home')),
      ));
      nav.currentState!.push(
          MaterialPageRoute<void>(builder: (_) => Harness(controller: c)));
      await tester.pumpAndSettle();
      c.show();
      await tester.pumpAndSettle();

      nav.currentState!.pop();
      await tester.pump();
      expect(c.isShowing, isFalse);
      await expectAnimatedClose(tester);
    });

    testWidgets('a page pushed over it', (tester) async {
      final c = await open(tester);
      Navigator.of(tester.element(find.byType(Harness))).push(
          MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('next'))));
      await tester.pump();
      expect(c.isShowing, isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Item 0'), findsNothing);
      // Coming back does not bring it back.
      Navigator.of(tester.element(find.text('next'))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Item 0'), findsNothing);
    });
  });

  testWidgets('open and close use the same curve and duration', (tester) async {
    final c = await open(tester);
    c.hide();
    await tester.pumpAndSettle();

    c.show();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final opening = popupAlpha(tester);
    await tester.pumpAndSettle();
    expect(popupAlpha(tester), 255);

    c.hide();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    final closing = popupAlpha(tester);
    // 50 ms into opening and 150 ms into closing are the same frame of the
    // same 200 ms curve.
    expect(opening, isNotNull);
    expect(closing, opening);
    await tester.pumpAndSettle();
  });

  testWidgets('scale origin is the arrow tip, both ways', (tester) async {
    final c = await open(tester, alignment: Alignment.topRight);
    final tip = c.placement!.arrowTip(10);
    c.hide();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final transform = (tester.layers
            .whereType<OpacityLayer>()
            .lastWhere((l) => l.firstChild is TransformLayer)
            .firstChild! as TransformLayer)
        .transform!;
    // The tip stays put while the rest scales toward it.
    final layout = tester.allRenderObjects
            .firstWhere((r) => r.runtimeType.toString() == 'RenderPopupLayout')
        as RenderBox;
    final local = tip - layout.localToGlobal(Offset.zero);
    final moved = MatrixUtils.transformPoint(transform, local);
    expect((moved - local).distance, lessThan(0.01));
    expect(transform.entry(0, 0), lessThan(1));
    await tester.pumpAndSettle();
  });

  testWidgets('hide then show mid-close turns it around', (tester) async {
    final c = await open(tester);
    c.hide();
    await tester.pump(const Duration(milliseconds: 50));
    c.show();
    expect(c.isShowing, isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Item 0'), findsOneWidget);
    expect(popupAlpha(tester), 255);
  });

  testWidgets('parent rebuilds while open update the popup', (tester) async {
    setScreen(tester, portrait);
    final c = ResponsivePopupController();
    late StateSetter setOuter;
    var rows = 2;
    await tester.pumpWidget(MaterialApp(
      home: StatefulBuilder(builder: (context, setState) {
        setOuter = setState;
        return Harness(controller: c, itemCount: rows);
      }),
    ));
    c.show();
    await tester.pumpAndSettle();
    setOuter(() => rows = 5);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Item 4'), findsOneWidget);
    // And while closing.
    c.hide();
    await tester.pump();
    setOuter(() => rows = 3);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('disposing the anchor removes the popup', (tester) async {
    final c = await open(tester);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pumpAndSettle();
    expect(c.isShowing, isFalse);
    expect(find.text('Item 0'), findsNothing);
  });

  testWidgets('maxHeight caps the popup and the list scrolls', (tester) async {
    setScreen(tester, portrait);
    final c = ResponsivePopupController();
    var tapped = -1;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topCenter,
          child: ResponsivePopupMenu(
            controller: c,
            position: PopupPosition.bottom,
            maxHeight: 200,
            icon: const Icon(Icons.more_vert),
            items: [
              for (var i = 0; i < 20; i++)
                SizedBox(
                  height: 40,
                  child: PopupItem(title: 'Item $i', onTap: () => tapped = i),
                ),
            ],
          ),
        ),
      ),
    ));
    c.show();
    await tester.pumpAndSettle();
    expect(c.placement!.rect.height, 200);
    await tester.scrollUntilVisible(find.text('Item 19'), 40,
        scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Item 19'));
    await tester.pumpAndSettle();
    expect(tapped, 19);
  });

  testWidgets('foregroundColor colors text and icons', (tester) async {
    const fg = Color(0xFF123456);
    final c = ResponsivePopupController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: ResponsivePopup(
            controller: c,
            style: const ResponsivePopupStyle(foregroundColor: fg),
            anchorBuilder: (_, c) =>
                IconButton(onPressed: c.toggle, icon: const Icon(Icons.add)),
            builder: (_) => Column(mainAxisSize: MainAxisSize.min, children: [
              PopupItem(title: 'Item', onTap: () {}),
              const Text('Plain'),
              const Icon(Icons.star, key: Key('icon')),
            ]),
          ),
        ),
      ),
    ));
    c.show();
    await tester.pumpAndSettle();
    Color? textColor(String s) =>
        tester.renderObject<RenderParagraph>(find.text(s)).text.style?.color;
    expect(textColor('Item'), fg);
    expect(textColor('Plain'), fg);
    final icon = tester.widget<RichText>(find.descendant(
        of: find.byKey(const Key('icon')), matching: find.byType(RichText)));
    expect(icon.text.style?.color, fg);
    // The anchor outside keeps the theme color.
    final anchorIcon = tester.widget<RichText>(find.descendant(
        of: find.byIcon(Icons.add), matching: find.byType(RichText)));
    expect(anchorIcon.text.style?.color, isNot(fg));
  });

  testWidgets('closes when its anchor scrolls off screen', (tester) async {
    setScreen(tester, portrait);
    final c = ResponsivePopupController();
    final scroll = ScrollController();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(
          controller: scroll,
          children: [
            const SizedBox(height: 300),
            Align(
              child: ResponsivePopupMenu(
                controller: c,
                icon: const Icon(Icons.more_vert),
                items: [PopupItem(title: 'Item', onTap: () {})],
              ),
            ),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    ));
    c.show();
    await tester.pumpAndSettle();
    // Partly scrolled: still open and following.
    scroll.jumpTo(200);
    await tester.pumpAndSettle();
    expect(c.isShowing, isTrue);
    scroll.jumpTo(800);
    await tester.pump();
    await tester.pump();
    expect(c.isShowing, isFalse);
    await tester.pumpAndSettle();
    expect(find.text('Item'), findsNothing);
  });
}
