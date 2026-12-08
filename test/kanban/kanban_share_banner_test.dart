import 'package:employeeos/core/share/share_cubit.dart';
import 'package:employeeos/view/kanban/presentation/widgets/kanban_share_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

const _file = SharedItem(
  path: '/cache/shared/a/doc.pdf',
  name: 'doc.pdf',
  mime: 'application/pdf',
  size: 10,
);

void main() {
  group('kanbanShareFiles', () {
    test('returns files only for a kanban share', () {
      const payload = SharePayload(files: [_file]);
      expect(
        kanbanShareFiles(const ShareState(
            pending: payload, destination: ShareDestination.kanban)),
        [_file],
      );
      expect(
        kanbanShareFiles(const ShareState(
            pending: payload, destination: ShareDestination.chat)),
        isNull,
      );
      // Still waiting on the "Send to" sheet.
      expect(kanbanShareFiles(const ShareState(pending: payload)), isNull);
      expect(kanbanShareFiles(const ShareState()), isNull);
    });

    test('returns null for a text-only share', () {
      expect(
        kanbanShareFiles(const ShareState(
          pending: SharePayload(text: 'hi'),
          destination: ShareDestination.kanban,
        )),
        isNull,
      );
    });
  });

  test('kanbanShareFileCount pluralises', () {
    expect(kanbanShareFileCount(1), '1 file');
    expect(kanbanShareFileCount(3), '3 files');
  });

  testWidgets('banner shows for a kanban share and Cancel clears it',
      (tester) async {
    final cubit = ShareCubit();
    addTearDown(cubit.close);
    await tester.pumpWidget(BlocProvider.value(
      value: cubit,
      child: const MaterialApp(home: Scaffold(body: KanbanShareBanner())),
    ));
    expect(find.textContaining('Pick a task'), findsNothing);

    await cubit.receive(const SharePayload(files: [_file, _file]));
    cubit.chooseDestination(ShareDestination.kanban);
    await tester.pump();
    expect(find.text('Pick a task to attach 2 files'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(cubit.state.pending, isNull);
    expect(find.textContaining('Pick a task'), findsNothing);
  });
}
