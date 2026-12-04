import 'dart:convert';
import 'dart:io';

import 'package:employeeos/core/auth/auth_error_handler.dart';
import 'package:employeeos/core/auth/bloc/auth_bloc.dart';
import 'package:employeeos/core/auth/data/auth_repository.dart';
import 'package:employeeos/core/share/share_cubit.dart';
import 'package:employeeos/core/share/share_sheet_listener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

import '../../helpers/fake_supabase.dart';

Map<String, dynamic> _session() => {
      'access_token': 'header.${base64Url.encode(utf8.encode(jsonEncode({
            'sub': 'u1',
            'exp': DateTime.now()
                    .add(const Duration(hours: 1))
                    .millisecondsSinceEpoch ~/
                1000,
          })))}.sig',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh-u1',
      'user': {
        'id': 'u1',
        'aud': 'authenticated',
        'email': 'a@b.com',
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': {},
        'user_metadata': {},
      },
    };

Future<http.Response> _server(http.Request req) async {
  if (req.url.path.endsWith('/token')) return jsonResponse(_session());
  if (req.url.path.endsWith('/logout')) return http.Response('', 204);
  return http.Response('not found', 404);
}

void main() {
  late Directory cache;
  late AuthBloc auth;
  late ShareCubit share;
  final navigatorKey = GlobalKey<NavigatorState>();

  setUp(() async {
    cache = await Directory.systemTemp.createTemp('share_listener_test');
    final client = fakeSupabaseClient(_server);
    auth = AuthBloc(AuthRepository(client), null, client);
    share = ShareCubit(cacheDir: () async => cache);
  });

  tearDown(() async {
    await share.close();
    await auth.close();
    AuthErrorHandler.clearRetryableErrorFlag();
    await cache.delete(recursive: true);
  });

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: auth),
            BlocProvider.value(value: share),
          ],
          child: ShareAppListener(
            navigatorKey: navigatorKey,
            child: MaterialApp(
              navigatorKey: navigatorKey,
              home: const SizedBox(),
            ),
          ),
        ),
      );

  testWidgets('signing out drops the pending share and its files',
      (tester) async {
    await pumpApp(tester);
    final file = await tester.runAsync(() async {
      auth.add(const AuthSignInRequested(email: 'a@b.com', password: 'x'));
      await pumpEventQueue(times: 50);
      final dir = Directory(p.join(cache.path, 'shared', 'one'))
        ..createSync(recursive: true);
      final file = File(p.join(dir.path, 'a.txt'))..writeAsStringSync('x');
      await share.receive(SharePayload(files: [
        SharedItem(path: file.path, name: 'a.txt', mime: 'text/plain', size: 1),
      ]));
      return file;
    });
    await tester.pump();
    expect(auth.state, isA<Authenticated>());
    expect(share.state.pending, isNotNull);

    await tester.runAsync(() async {
      auth.add(AuthSignOutRequested());
      await pumpEventQueue(times: 50);
    });
    // clear() deletes on the real file system: let that I/O finish.
    for (var i = 0; i < 5; i++) {
      await tester.pump();
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)));
    }

    expect(auth.state, isA<Unauthenticated>());
    expect(share.state.pending, isNull);
    expect(file!.existsSync(), isFalse);
  });

  testWidgets('a share kept while signed out survives', (tester) async {
    await pumpApp(tester);
    await tester.runAsync(() async {
      auth.add(AuthLoggedOut());
      await pumpEventQueue(times: 20);
      await share.receive(const SharePayload(text: 'hi'));
    });
    await tester.pump();
    expect(share.state.pending?.text, 'hi');
  });

  testWidgets('skipped files are toasted once, then acknowledged',
      (tester) async {
    await pumpApp(tester);
    await tester.runAsync(() => share.receive(const SharePayload(
        skipped: [SkippedItem('big.mov', SkipReason.tooLarge)])));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text("Shared file can't be sent"), findsOneWidget);
    expect(find.text('Over 25 MB: big.mov'), findsOneWidget);
    expect(share.state.skipped, isEmpty);

    // Let the toast's auto-close timer finish.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });
}
