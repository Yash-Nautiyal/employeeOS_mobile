import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:employeeos/view/chat/domain/index.dart';
import 'package:employeeos/view/chat/presentation/index.dart';

import 'fake_chat_repository.dart';

void main() {
  Conversation chat(String id, String other, {int unread = 0}) => Conversation(
        id: id,
        participants: [person('me'), person(other)],
        messages: const [],
        type: ConversationType.oneToOne,
        unreadCount: unread,
      );

  final chats = [chat('a', 'Ann', unread: 3), chat('b', 'Bob')];

  Future<void> pump(WidgetTester tester,
          {List<Conversation>? list, List<Participant> online = const []}) =>
      tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: Scaffold(
            body: Builder(
              builder: (context) => ChatNav(
                theme: Theme.of(context),
                currentUserId: 'me',
                conversations: list ?? chats,
                onlineParticipants: online,
                onConversationTap: (_) {},
                onNewChat: () {},
              ),
            ),
          ),
        ),
      ));

  testWidgets('the bottom bar filters the list and labels only the selection',
      (tester) async {
    await pump(tester);
    expect(find.text('Ann'), findsOneWidget);
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Unread'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Unread, 1'));
    await tester.pumpAndSettle();

    expect(find.text('Unread'), findsOneWidget);
    expect(find.text('All'), findsNothing);
    expect(find.text('Ann'), findsOneWidget);
    expect(find.text('Bob'), findsNothing);
    // The unread count sits after the name.
    expect(find.text('3'), findsOneWidget);
  });

  testWidgets('the bar steps aside while the keyboard is up', (tester) async {
    await pump(tester);
    expect(find.byType(ChatCategoryBar), findsOneWidget);

    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();
    expect(find.byType(ChatCategoryBar), findsNothing);

    tester.view.resetViewInsets();
    await tester.pump();
    expect(find.byType(ChatCategoryBar), findsOneWidget);
  });

  testWidgets('a list that fits keeps the online strip; a long one hides it',
      (tester) async {
    Future<double> stripTopAfterDrag() async {
      await tester.drag(find.text('Ann').last, const Offset(0, -400));
      await tester.pumpAndSettle();
      return tester.getTopLeft(find.text('Online')).dy;
    }

    final online = [person('Ann')];
    await pump(tester, online: online);
    final before = tester.getTopLeft(find.text('Online')).dy;
    expect(await stripTopAfterDrag(), before);

    final many = [
      chat('a', 'Ann'),
      for (var i = 0; i < 30; i++) chat('c$i', 'P$i'),
    ];
    await pump(tester, list: many, online: online);
    await tester.drag(find.text('Ann').last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Online'), findsNothing);
  });
}
