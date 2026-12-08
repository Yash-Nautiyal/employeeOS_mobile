import 'dart:convert';

import 'package:employeeos/core/auth/auth_error_handler.dart';
import 'package:employeeos/core/auth/bloc/auth_bloc.dart';
import 'package:employeeos/core/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../helpers/fake_supabase.dart';

Map<String, dynamic> _session(String userId) => {
      'access_token': 'header.${base64Url.encode(utf8.encode(jsonEncode({
            'sub': userId,
            'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
          })))}.sig',
      'token_type': 'bearer',
      'expires_in': 3600,
      'refresh_token': 'refresh-$userId',
      'user': {
        'id': userId,
        'aud': 'authenticated',
        'email': 'a@b.com',
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': {},
        'user_metadata': {},
      },
    };

/// Simulated GoTrue server: password grant succeeds only for "right".
Future<http.Response> _server(http.Request req) async {
  final path = req.url.path;
  if (path.endsWith('/token')) {
    final body = jsonDecode(req.body) as Map<String, dynamic>;
    if (body['password'] == 'right') return jsonResponse(_session('u1'));
    return jsonResponse(
        {'error': 'invalid_grant', 'msg': 'Invalid login credentials'}, 400);
  }
  if (path.endsWith('/logout')) return http.Response('', 204);
  if (path.endsWith('/recover')) return jsonResponse({});
  return http.Response('not found', 404);
}

void main() {
  late SupabaseClient client;
  late AuthBloc bloc;
  late List<AuthState> states;

  Future<void> settle() => pumpEventQueue(times: 50);

  setUp(() async {
    client = fakeSupabaseClient(_server);
    bloc = AuthBloc(AuthRepository(client), null, client);
    states = [];
    bloc.stream.listen(states.add);
    await settle();
  });

  tearDown(() async {
    await bloc.close();
    AuthErrorHandler.clearRetryableErrorFlag();
  });

  test('successful sign-in ends Authenticated with the user', () async {
    states.clear();
    bloc.add(const AuthSignInRequested(email: 'a@b.com', password: 'right'));
    await settle();
    expect(states.first, isA<AuthLoading>());
    expect(states.whereType<AuthSuccessState>(), hasLength(1));
    expect(bloc.state, isA<Authenticated>());
    expect((bloc.state as Authenticated).user.id, 'u1');
  });

  test('wrong password surfaces server message and stays logged out',
      () async {
    states.clear();
    bloc.add(const AuthSignInRequested(email: 'a@b.com', password: 'wrong'));
    await settle();
    expect(states.whereType<AuthError>().single.message,
        contains('Invalid login credentials'));
    expect(bloc.state, isA<Unauthenticated>());
  });

  test('sign-out returns to Unauthenticated', () async {
    bloc.add(const AuthSignInRequested(email: 'a@b.com', password: 'right'));
    await settle();
    expect(bloc.state, isA<Authenticated>());
    bloc.add(AuthSignOutRequested());
    await settle();
    expect(bloc.state, isA<Unauthenticated>());
    expect(client.auth.currentSession, isNull);
  });

  test('reset password always reports generic success', () async {
    states.clear();
    bloc.add(const AuthResetPasswordRequested(email: 'x@y.com'));
    await settle();
    expect(states.whereType<AuthSuccessState>().single.message,
        contains('If an account exists for x@y.com'));
    expect(bloc.state, isA<Unauthenticated>());
  });
}
