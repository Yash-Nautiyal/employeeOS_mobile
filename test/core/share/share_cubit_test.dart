import 'dart:io';

import 'package:employeeos/core/share/share_cubit.dart';
import 'package:employeeos/core/share/share_intent_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('SharePayload.fromMap', () {
    test('parses files and text', () {
      final payload = SharePayload.fromMap(const {
        'files': [
          {
            'path': '/cache/shared/a/photo.jpg',
            'name': 'photo.jpg',
            'mime': 'image/jpeg',
            'size': 42,
          },
        ],
        'text': 'hello',
      });
      expect(payload.files, const [
        SharedItem(
          path: '/cache/shared/a/photo.jpg',
          name: 'photo.jpg',
          mime: 'image/jpeg',
          size: 42,
        ),
      ]);
      expect(payload.text, 'hello');
      expect(payload.folders, {'/cache/shared/a'});
    });

    test('fills defaults and drops files without a path', () {
      final payload = SharePayload.fromMap(const {
        'files': [
          {'path': '/cache/shared/a/doc.pdf'},
          {'name': 'no-path.txt'},
          'not a map',
        ],
        'text': '   ',
      });
      expect(payload.files.single.name, 'doc.pdf');
      expect(payload.files.single.mime, 'application/octet-stream');
      expect(payload.files.single.size, 0);
      expect(payload.text, isNull);
    });

    test('parses a known destination, ignores unknown ones', () {
      SharePayload parse(Object? d) =>
          SharePayload.fromMap({'text': 'hi', 'destination': d});
      expect(parse('chat').destination, ShareDestination.chat);
      expect(parse('files').destination, ShareDestination.files);
      expect(parse('kanban').destination, ShareDestination.kanban);
      expect(parse('calendar').destination, isNull);
      expect(parse(3).destination, isNull);
      expect(SharePayload.fromMap(const {'text': 'hi'}).destination, isNull);
    });

    test('empty map is an empty payload', () {
      expect(SharePayload.fromMap(const {}).isEmpty, isTrue);
    });

    test('parses files the native side skipped', () {
      final payload = SharePayload.fromMap(const {
        'files': [],
        'skipped': [
          {'name': 'big.mov', 'reason': 'too_large'},
          {'name': 'odd.bin', 'reason': 'something_new'},
          {'reason': 'too_many'},
        ],
      });
      expect(payload.isEmpty, isTrue);
      expect(payload.skipped, const [
        SkippedItem('big.mov', SkipReason.tooLarge),
        SkippedItem('odd.bin', SkipReason.unreadable),
      ]);
    });
  });

  group('ShareLimits', () {
    SharedItem item(String name, {int size = 1, String mime = 'x/y'}) =>
        SharedItem(
            path: '/c/shared/a/$name', name: name, mime: mime, size: size);

    test('rejects too large, too many and blocked types', () {
      expect(ShareLimits.reject(item('a.pdf'), 0), isNull);
      expect(
        ShareLimits.reject(
            item('a.pdf', size: ShareLimits.maxFileBytes + 1), 0),
        SkipReason.tooLarge,
      );
      expect(ShareLimits.reject(item('a.pdf'), ShareLimits.maxFiles),
          SkipReason.tooMany);
      expect(ShareLimits.reject(item('setup.APK'), 0), SkipReason.blockedType);
      expect(
        ShareLimits.reject(
            item('noext', mime: 'application/vnd.android.package-archive'), 0),
        SkipReason.blockedType,
      );
    });

    test('describe groups names by reason', () {
      expect(
        ShareLimits.describe(const [
          SkippedItem('a.mov', SkipReason.tooLarge),
          SkippedItem('b.exe', SkipReason.blockedType),
          SkippedItem('c.mov', SkipReason.tooLarge),
        ]),
        'Over 25 MB: a.mov, c.mov\nFile type not allowed: b.exe',
      );
    });
  });

  group('ShareCubit', () {
    late Directory cache;
    late ShareCubit cubit;

    setUp(() async {
      cache = await Directory.systemTemp.createTemp('share_test');
      cubit = ShareCubit(cacheDir: () async => cache);
    });

    tearDown(() async {
      await cubit.close();
      await cache.delete(recursive: true);
    });

    Future<SharePayload> share(String id,
        {List<String> names = const ['f.txt'], int size = 1}) async {
      final dir = Directory(p.join(cache.path, 'shared', id));
      await dir.create(recursive: true);
      return SharePayload(files: [
        for (final name in names)
          SharedItem(
            path: (File(p.join(dir.path, name))..writeAsStringSync('x')).path,
            name: name,
            mime: 'text/plain',
            size: size,
          ),
      ]);
    }

    test('new share replaces pending and deletes the old folder', () async {
      final first = await share('one');
      final second = await share('two');

      await cubit.receive(first);
      cubit.chooseDestination(ShareDestination.files);
      await cubit.receive(second);

      expect(cubit.state.pending, second);
      expect(cubit.state.destination, isNull);
      expect(Directory(first.folders.single).existsSync(), isFalse);
      expect(Directory(second.folders.single).existsSync(), isTrue);
    });

    test('same share twice keeps its files', () async {
      final first = await share('one');
      await cubit.receive(first);
      await cubit.receive(first);
      expect(Directory(first.folders.single).existsSync(), isTrue);
    });

    test('a fitting preset destination is set on receive', () async {
      final files = await share('one');
      await cubit.receive(SharePayload(
          files: files.files, destination: ShareDestination.kanban));
      expect(cubit.state.destination, ShareDestination.kanban);
      expect(cubit.state.awaitingDestination, isFalse);

      await cubit.receive(
          const SharePayload(text: 'hi', destination: ShareDestination.chat));
      expect(cubit.state.destination, ShareDestination.chat);
    });

    test('a preset that no longer fits falls back to asking', () async {
      // Text only: Files needs a file.
      await cubit.receive(
          const SharePayload(text: 'hi', destination: ShareDestination.files));
      expect(cubit.state.awaitingDestination, isTrue);

      // Every file dropped by the limits, caption left.
      final big = await share('two', size: ShareLimits.maxFileBytes + 1);
      await cubit.receive(SharePayload(
          files: big.files,
          text: 'caption',
          destination: ShareDestination.kanban));
      expect(cubit.state.pending!.text, 'caption');
      expect(cubit.state.pending!.files, isEmpty);
      expect(cubit.state.awaitingDestination, isTrue);
    });

    test('chooseDestination keeps pending', () async {
      final first = await share('one');
      await cubit.receive(first);
      cubit.chooseDestination(ShareDestination.chat);
      expect(cubit.state.pending, first);
      expect(cubit.state.destination, ShareDestination.chat);
    });

    test('clear resets state and deletes the folder', () async {
      final first = await share('one');
      await cubit.receive(first);
      await cubit.clear();
      expect(cubit.state, const ShareState());
      expect(Directory(first.folders.single).existsSync(), isFalse);
    });

    test('clear never deletes folders outside shared/', () async {
      final outside = File(p.join(cache.path, 'keep.txt'))
        ..writeAsStringSync('x');
      await cubit.receive(SharePayload(files: [
        SharedItem(path: outside.path, name: 'k', mime: 'text/plain', size: 1),
      ]));
      await cubit.clear();
      expect(outside.existsSync(), isTrue);
    });

    test('drops files over the limits, deletes them and reports them',
        () async {
      final payload = await share('one', names: [
        for (var i = 0; i < ShareLimits.maxFiles; i++) 'f$i.txt',
        'tool.exe',
        'extra.txt',
      ]);
      await cubit.receive(payload);

      final kept = cubit.state.pending!.files;
      expect(kept, hasLength(ShareLimits.maxFiles));
      expect(kept.map((f) => f.name), isNot(contains('tool.exe')));
      expect(cubit.state.skipped, const [
        SkippedItem('tool.exe', SkipReason.tooMany),
        SkippedItem('extra.txt', SkipReason.tooMany),
      ]);
      expect(File(payload.files.last.path).existsSync(), isFalse);
      expect(File(kept.first.path).existsSync(), isTrue);
    });

    test('a share with nothing usable keeps the pending one and reports',
        () async {
      final first = await share('one');
      await cubit.receive(first);
      cubit.chooseDestination(ShareDestination.files);
      final big = await share('big',
          names: ['big.mov'], size: ShareLimits.maxFileBytes + 1);

      await cubit.receive(big);

      expect(cubit.state.pending, first);
      expect(cubit.state.destination, ShareDestination.files);
      expect(cubit.state.skipped,
          const [SkippedItem('big.mov', SkipReason.tooLarge)]);
      expect(Directory(big.folders.single).existsSync(), isFalse);
      expect(Directory(first.folders.single).existsSync(), isTrue);
    });

    test('native-only skips are reported without opening a share', () async {
      await cubit.receive(const SharePayload(
          skipped: [SkippedItem('x.mov', SkipReason.tooLarge)]));
      expect(cubit.state.pending, isNull);
      expect(cubit.state.awaitingDestination, isFalse);
      expect(cubit.state.skipped, hasLength(1));
    });

    test('skippedShown clears the notice but keeps the share', () async {
      final payload = await share('one', names: ['a.txt', 'b.apk']);
      await cubit.receive(payload);
      expect(cubit.state.skipped, isNotEmpty);

      cubit.skippedShown();

      expect(cubit.state.skipped, isEmpty);
      expect(cubit.state.pending!.files.single.name, 'a.txt');
    });

    test('the same oversize share twice is reported twice', () async {
      const tooBig =
          SharePayload(skipped: [SkippedItem('x.mov', SkipReason.tooLarge)]);
      await cubit.receive(tooBig);
      cubit.skippedShown();
      await cubit.receive(tooBig);
      expect(cubit.state.skipped, hasLength(1));
    });

    test('start keeps the launch share and purges leftovers', () async {
      final launch = await share('launch');
      final leftover = await share('leftover');
      // Older than the purge age.
      await Process.run(
          'touch', ['-t', '202001010000', leftover.folders.single]);
      final started = ShareCubit(
        service: _FakeService(launch),
        cacheDir: () async => cache,
      );
      addTearDown(started.close);

      await started.start();

      expect(started.state.pending, launch);
      expect(Directory(launch.folders.single).existsSync(), isTrue);
      expect(Directory(leftover.folders.single).existsSync(), isFalse);
    });

    test('purgeStale deletes old folders but not the pending one', () async {
      final pending = await share('pending');
      final stale = await share('stale');
      await cubit.receive(pending);

      await cubit.purgeStale(maxAge: Duration.zero);

      expect(Directory(pending.folders.single).existsSync(), isTrue);
      expect(Directory(stale.folders.single).existsSync(), isFalse);
    });
  });
}

class _FakeService extends ShareIntentService {
  _FakeService(this.initial);

  final SharePayload initial;

  @override
  Future<SharePayload?> initialShare() async => initial;

  @override
  Stream<SharePayload> get shares => const Stream.empty();
}
