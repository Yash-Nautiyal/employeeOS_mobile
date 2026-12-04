import 'dart:convert';
import 'dart:io';

import 'package:employeeos/core/auth/auth_error_handler.dart';
import 'package:employeeos/core/auth/bloc/auth_bloc.dart';
import 'package:employeeos/core/auth/data/auth_repository.dart';
import 'package:employeeos/core/routing/app_routes/auth_router_refresh_notifier.dart';
import 'package:employeeos/core/share/share_cubit.dart';
import 'package:employeeos/core/share/share_sheet_listener.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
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
  return http.Response('not found', 404);
}

void main() {
  late Directory cache;
  late AuthBloc auth;
  late ShareCubit share;
  late GoRouter router;

  setUp(() async {
    cache = await Directory.systemTemp.createTemp('share_sheet_test');
    final client = fakeSupabaseClient(_server);
    auth = AuthBloc(AuthRepository(client), null, client);
    share = ShareCubit(cacheDir: () async => cache);
    // Same shape as the app: the /app shell is wrapped in ShareSheetListener
    // and only reachable when signed in.
    router = GoRouter(
      initialLocation: '/auth',
      refreshListenable: AuthRouterRefreshNotifier(auth.stream),
      redirect: (_, state) {
        final signedIn = auth.state is Authenticated;
        final path = state.uri.path;
        if (!signedIn && path.startsWith('/app')) return '/auth';
        if (signedIn && path == '/auth') return '/app/user';
        return null;
      },
      routes: [
        GoRoute(path: '/auth', builder: (_, __) => const Text('page /auth')),
        ShellRoute(
          builder: (_, __, child) => ShareSheetListener(child: child),
          routes: [
            for (final path in [
              '/app/user',
              '/app/chat',
              '/app/files',
              '/app/kanban',
            ])
              GoRoute(path: path, builder: (_, __) => Text('page $path')),
          ],
        ),
      ],
    );
  });

  tearDown(() async {
    router.dispose();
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
          child: MaterialApp.router(routerConfig: router),
        ),
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => pumpEventQueue(times: 20));
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.runAsync(() async {
      auth.add(const AuthSignInRequested(email: 'a@b.com', password: 'x'));
      await pumpEventQueue(times: 50);
    });
    await settle(tester);
    expect(auth.state, isA<Authenticated>());
  }

  Future<SharePayload> fileShare(ShareDestination? destination,
      {String text = 'caption'}) async {
    final dir = Directory(p.join(cache.path, 'shared', 'one'))
      ..createSync(recursive: true);
    final file = File(p.join(dir.path, 'a.txt'))..writeAsStringSync('x');
    return SharePayload(
      files: [
        SharedItem(path: file.path, name: 'a.txt', mime: 'text/plain', size: 1),
      ],
      text: text,
      destination: destination,
    );
  }

  testWidgets('a preset destination opens its section without the sheet',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester);
    expect(find.text('page /app/user'), findsOneWidget);

    final payload = await fileShare(ShareDestination.files);
    await tester.runAsync(() => share.receive(payload));
    await settle(tester);

    expect(find.text('page /app/files'), findsOneWidget);
    expect(find.text('Send to'), findsNothing);
    expect(share.state.destination, ShareDestination.files);
    expect(share.state.pending, isNotNull);
  });

  testWidgets('a preset that does not fit falls back to the sheet',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester);

    await tester.runAsync(() => share.receive(const SharePayload(
        text: 'just text', destination: ShareDestination.kanban)));
    await settle(tester);

    expect(find.text('Send to'), findsOneWidget);
    expect(find.text('Kanban'), findsNothing); // text-only: Chat only
    expect(find.text('page /app/user'), findsOneWidget);
    expect(share.state.awaitingDestination, isTrue);

    await tester.tap(find.text('Chat'));
    await settle(tester);
    expect(find.text('page /app/chat'), findsOneWidget);
    expect(share.state.destination, ShareDestination.chat);
  });

  testWidgets('signed out, the preset survives sign-in and skips the sheet',
      (tester) async {
    await pumpApp(tester);
    await tester.runAsync(() async {
      auth.add(AuthLoggedOut());
      await pumpEventQueue(times: 20);
    });
    await settle(tester);
    expect(find.text('page /auth'), findsOneWidget);

    await tester.runAsync(() => share.receive(
        const SharePayload(text: 'hello', destination: ShareDestination.chat)));
    await settle(tester);
    expect(find.text('page /auth'), findsOneWidget);
    expect(share.state.destination, ShareDestination.chat);

    await signIn(tester);
    expect(find.text('page /app/chat'), findsOneWidget);
    expect(find.text('Send to'), findsNothing);
  });

  testWidgets('a preset share arriving while the sheet is open closes it',
      (tester) async {
    await pumpApp(tester);
    await signIn(tester);

    await tester.runAsync(() => share.receive(const SharePayload(text: 'one')));
    await settle(tester);
    expect(find.text('Send to'), findsOneWidget);

    final payload = await fileShare(ShareDestination.kanban);
    await tester.runAsync(() => share.receive(payload));
    await settle(tester);

    expect(find.text('Send to'), findsNothing);
    expect(find.text('page /app/kanban'), findsOneWidget);
    expect(share.state.pending?.files, payload.files);
  });
}
