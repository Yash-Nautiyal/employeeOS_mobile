import 'dart:async';
import 'dart:io';

import 'package:employeeos/core/share/share_cubit.dart';
import 'package:employeeos/view/chat/presentation/utils/chat_share.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  const file = SharedItem(
    path: '/cache/shared/a/photo.jpg',
    name: 'photo.jpg',
    mime: 'image/jpeg',
    size: 42,
  );
  const payload = SharePayload(files: [file]);
  const chatShare =
      ShareState(pending: payload, destination: ShareDestination.chat);

  group('chatShareToOpen', () {
    test('opens a pending chat share once there is a target', () {
      expect(
          chatShareToOpen(chatShare, handled: null, hasTarget: true), payload);
    });

    test('waits for a target (new chat without a participant)', () {
      expect(
          chatShareToOpen(chatShare, handled: null, hasTarget: false), isNull);
    });

    test('does not reopen on rebuilds', () {
      expect(chatShareToOpen(chatShare, handled: payload, hasTarget: true),
          isNull);
    });

    test('opens a newer share that replaced the handled one', () {
      const newer = SharePayload(text: 'hello');
      expect(
        chatShareToOpen(
          const ShareState(pending: newer, destination: ShareDestination.chat),
          handled: payload,
          hasTarget: true,
        ),
        newer,
      );
    });

    test('ignores shares for other sections or still choosing', () {
      for (final destination in [null, ShareDestination.files]) {
        expect(
          chatShareToOpen(
            ShareState(pending: payload, destination: destination),
            handled: null,
            hasTarget: true,
          ),
          isNull,
        );
      }
    });
  });

  test('clear(after:) hides the share now, deletes files once upload ends',
      () async {
    final cache = await Directory.systemTemp.createTemp('chat_share_test');
    addTearDown(() => cache.delete(recursive: true));
    final folder = Directory(p.join(cache.path, 'shared', 'abc'))
      ..createSync(recursive: true);
    final shared = File(p.join(folder.path, 'a.txt'))..writeAsStringSync('x');
    final cubit = ShareCubit(cacheDir: () async => cache);
    addTearDown(cubit.close);
    await cubit.receive(SharePayload(files: [
      SharedItem(path: shared.path, name: 'a.txt', mime: 'text/plain', size: 1),
    ]));

    final upload = Completer<void>();
    final cleared = cubit.clear(after: upload.future);
    expect(cubit.state.pending, isNull);
    await Future<void>.delayed(Duration.zero);
    expect(folder.existsSync(), isTrue);

    upload.complete();
    await cleared;
    expect(folder.existsSync(), isFalse);
  });
}
