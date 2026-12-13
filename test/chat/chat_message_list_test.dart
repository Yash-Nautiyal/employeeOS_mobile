import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/core/index.dart';
import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

void main() {
  // Three days of ten messages each, newest first like the screen passes.
  final days = [
    DateTime(2026, 5, 1),
    DateTime(2026, 5, 2),
    DateTime(2026, 5, 3)
  ];
  final messages = [
    for (var d = 0; d < days.length; d++)
      for (var i = 0; i < 10; i++)
        TextMessage(
          id: 'm$d-$i',
          authorId: 'me',
          // Minutes apart so every message gets its own timestamp row.
          createdAt: days[d].add(Duration(minutes: i * 5)),
          text: 'm$d-$i',
        ),
  ].reversed.toList();

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatMessageList(
          messages: messages,
          theme: ThemeData.dark(),
          currentUserId: 'me',
          participants: const [],
          onSwipeMessage: (_) {},
          onReact: (_, __) {},
          onRetry: (_) {},
          onDiscard: (_) {},
        ),
      ),
    ));
  }

  /// The label in the sticky chip (the one inside the AnimatedOpacity).
  String stickyLabel(WidgetTester tester) => tester
      .widget<Text>(find.descendant(
        of: find.byType(AnimatedOpacity),
        matching: find.byType(Text),
      ))
      .data!;

  /// The date of the topmost message text that is at least partly visible.
  String topVisibleDate(WidgetTester tester) {
    final listTop = tester.getTopLeft(find.byType(ChatMessageList)).dy;
    TextMessage? top;
    var best = double.infinity;
    for (final m in messages.cast<TextMessage>()) {
      final f = find.text(m.text);
      if (f.evaluate().isEmpty) continue;
      final rect = tester.getRect(f);
      if (rect.bottom <= listTop) continue;
      if (rect.top < best) {
        best = rect.top;
        top = m;
      }
    }
    return formatDate(top!.createdAt);
  }

  testWidgets('sticky date follows the topmost visible message',
      (tester) async {
    await pumpList(tester);

    // Scroll back through history in steps, checking each stop.
    for (var step = 0; step < 6; step++) {
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump(); // layout, then the sticky measures
      await tester.pump();
      expect(stickyLabel(tester), topVisibleDate(tester), reason: 'step $step');
    }

    // At the very top it is the oldest day.
    await tester.drag(find.byType(ListView), const Offset(0, 20000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, 10));
    await tester.pump();
    await tester.pump();
    expect(stickyLabel(tester), formatDate(days.first));
  });

  testWidgets('"No new messages" shows only while pulled past the newest',
      (tester) async {
    await pumpList(tester);
    await tester.pumpAndSettle();
    expect(find.text('No new messages'), findsNothing);

    // Drag the newest message up past the bottom and hold it there.
    final drag = await tester.startGesture(tester.getCenter(find.text('m2-9')));
    for (var i = 0; i < 6; i++) {
      await drag.moveBy(const Offset(0, -30));
      await tester.pump();
    }
    expect(find.text('No new messages'), findsOneWidget);

    // Let go: the list springs back and the hint goes with it.
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('No new messages'), findsNothing);
  });

  testWidgets('a reply shows the message it answers', (tester) async {
    final original = TextMessage(
        id: 'a', authorId: 'me', createdAt: days.first, text: 'original');
    final reply = TextMessage(
      id: 'b',
      authorId: 'me',
      createdAt: days.first.add(const Duration(minutes: 1)),
      text: 'answer',
      replyTo: original.dbId,
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatMessageList(
          messages: [reply, original],
          theme: ThemeData.dark(),
          currentUserId: 'me',
          participants: const [],
          onSwipeMessage: (_) {},
          onReact: (_, __) {},
          onRetry: (_) {},
          onDiscard: (_) {},
        ),
      ),
    ));
    // Once as its own bubble, once quoted in the reply.
    expect(find.text('original'), findsNWidgets(2));
  });

  testWidgets('a reply to a missing message says so', (tester) async {
    final reply = TextMessage(
      id: 'b',
      authorId: 'me',
      createdAt: days.first,
      text: 'answer',
      replyTo: 'gone',
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatMessageList(
          messages: [reply],
          theme: ThemeData.dark(),
          currentUserId: 'me',
          participants: const [],
          onSwipeMessage: (_) {},
          onReact: (_, __) {},
          onRetry: (_) {},
          onDiscard: (_) {},
        ),
      ),
    ));
    expect(find.text('Original message unavailable'), findsOneWidget);
  });

  testWidgets('pending and failed sends show, retry and delete call back',
      (tester) async {
    final retried = <String>[], discarded = <String>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatMessageList(
          messages: const [],
          theme: ThemeData.dark(),
          currentUserId: 'me',
          participants: const [],
          onSwipeMessage: (_) {},
          onReact: (_, __) {},
          pending: const [
            PendingMessage(localId: 'l1', text: 'on its way'),
            PendingMessage(localId: 'l2', text: 'broke', failed: true),
          ],
          onRetry: retried.add,
          onDiscard: discarded.add,
        ),
      ),
    ));
    expect(find.text('on its way'), findsOneWidget);
    expect(find.text('Sending…'), findsOneWidget);
    expect(find.text('Not sent'), findsOneWidget);
    await tester.pumpAndSettle(); // let the bubbles rise into place
    await tester.tap(find.text('Retry'));
    await tester.tap(find.text('Delete'));
    expect(retried, ['l2']);
    expect(discarded, ['l2']);
  });

  group('new messages pill', () {
    Widget list(List<ChatMessage> items) => MaterialApp(
          home: Scaffold(
            body: ChatMessageList(
              messages: items,
              theme: ThemeData.dark(),
              currentUserId: 'me',
              participants: const [],
              onSwipeMessage: (_) {},
              onReact: (_, __) {},
              onRetry: (_) {},
              onDiscard: (_) {},
            ),
          ),
        );
    TextMessage from(String author, String id) => TextMessage(
        id: id, authorId: author, createdAt: DateTime(2026, 5, 4), text: id);
    // The count pill, not the "No new messages" hint.
    final pill = find.textContaining(RegExp(r'^\d+ new message'));

    testWidgets('theirs while scrolled up shows it; tap goes down',
        (tester) async {
      await tester.pumpWidget(list(messages));
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();

      await tester.pumpWidget(list([from('ann', 'n1'), ...messages]));
      await tester.pump();
      expect(find.text('1 new message'), findsOneWidget);

      await tester.tap(pill);
      await tester.pumpAndSettle();
      expect(pill, findsNothing);
      expect(find.text('n1'), findsOneWidget);
    });

    testWidgets('at the bottom, no pill', (tester) async {
      await tester.pumpWidget(list(messages));
      await tester.pumpWidget(list([from('ann', 'n1'), ...messages]));
      await tester.pump();
      expect(pill, findsNothing);
    });

    testWidgets('scrolling back down clears it', (tester) async {
      await tester.pumpWidget(list(messages));
      await tester.drag(find.byType(ListView), const Offset(0, 600));
      await tester.pumpAndSettle();
      await tester.pumpWidget(
          list([from('ann', 'n2'), from('ann', 'n1'), ...messages]));
      await tester.pump();
      expect(find.text('2 new messages'), findsOneWidget);

      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(pill, findsNothing);
    });
  });

  group('bubbles', () {
    Participant who(String id) => Participant(
        id: id,
        name: 'Name $id',
        avatarUrl: '',
        status: ParticipantStatus.online);

    Future<void> pumpWith(WidgetTester tester, List<Participant> people) =>
        tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: ChatMessageList(
              messages: [
                TextMessage(
                  id: 'x',
                  authorId: 'ann',
                  createdAt: DateTime(2026, 5, 1, 10, 20),
                  text: 'hello',
                ),
              ],
              theme: ThemeData.dark(),
              currentUserId: 'me',
              participants: people,
              onSwipeMessage: (_) {},
              onReact: (_, __) {},
              onRetry: (_) {},
              onDiscard: (_) {},
            ),
          ),
        ));

    testWidgets('a one-to-one bubble carries its time and no name',
        (tester) async {
      await pumpWith(tester, [who('me'), who('ann')]);
      expect(find.text('hello'), findsOneWidget);
      expect(find.text('10:20 AM'), findsOneWidget);
      expect(find.text('Name ann'), findsNothing);
    });

    testWidgets('a group bubble names who wrote it', (tester) async {
      await pumpWith(tester, [who('me'), who('ann'), who('bob')]);
      expect(find.text('Name ann'), findsOneWidget);
    });
  });

  testWidgets('a pending photo reply shows its album, quote and day',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ChatMessageList(
          messages: [
            TextMessage(
                id: 'm0',
                authorId: 'me',
                createdAt: DateTime(2026, 5, 1),
                text: 'orig'),
          ],
          theme: ThemeData.dark(),
          currentUserId: 'me',
          participants: const [],
          onSwipeMessage: (_) {},
          onReact: (_, __) {},
          pending: [
            PendingMessage(
              localId: 'p1',
              text: 'cap',
              replyTo: 'm0',
              attachments: [for (final n in 'abc'.split('')) File('/x/$n.jpg')],
            ),
          ],
          onRetry: (_) {},
          onDiscard: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    // Today's divider is there before the real message arrives.
    expect(find.text(formatDate(DateTime.now())), findsWidgets);
    // The quote above the pending bubble, plus the original.
    expect(find.text('orig'), findsNWidgets(2));
    // Three photos draw as one album with its time, not "3 files".
    expect(find.byType(ChatTimeChip), findsOneWidget);
    expect(find.text('3 files'), findsNothing);
    expect(find.text('cap'), findsOneWidget);
  });

  group('older pages', () {
    Widget list(List<ChatMessage> msgs,
            {bool loading = false, VoidCallback? onLoadOlder}) =>
        MaterialApp(
          home: Scaffold(
            body: ChatMessageList(
              messages: msgs,
              theme: ThemeData.dark(),
              currentUserId: 'me',
              participants: const [],
              onSwipeMessage: (_) {},
              onReact: (_, __) {},
              onRetry: (_) {},
              onDiscard: (_) {},
              hasMore: true,
              loadingOlder: loading,
              onLoadOlder: onLoadOlder,
            ),
          ),
        );

    testWidgets('scrolling near the top asks for more; a spinner shows',
        (tester) async {
      var asked = 0;
      await tester.pumpWidget(list(messages, onLoadOlder: () => asked++));
      await tester.pump();
      expect(asked, 0, reason: 'the newest messages fill the screen');
      // Reversed: dragging down goes back in time.
      await tester.drag(find.byType(ListView), const Offset(0, 5000));
      await tester.pumpAndSettle();
      expect(asked, greaterThan(0));

      await tester.pumpWidget(list(messages, loading: true));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('a thread too short to scroll asks at once', (tester) async {
      var asked = 0;
      await tester.pumpWidget(
          list(messages.take(2).toList(), onLoadOlder: () => asked++));
      await tester.pump();
      expect(asked, 1);
    });

    testWidgets('an older page keeps the view still and raises no pill',
        (tester) async {
      final theirs = [
        for (var i = 0; i < 40; i++)
          TextMessage(
            id: 't$i',
            authorId: 'ann',
            createdAt: DateTime(2026, 5, 1).add(Duration(minutes: i * 5)),
            text: 't$i',
          ),
      ].reversed.toList();
      await tester.pumpWidget(list(theirs.take(20).toList()));
      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pumpAndSettle();
      final before = tester.getRect(find.text('t30'));

      await tester.pumpWidget(list(theirs));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('t30')), before);
      expect(find.textContaining('new message'), findsNothing);
    });
  });
}
