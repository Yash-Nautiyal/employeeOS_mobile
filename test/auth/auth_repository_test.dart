import 'dart:convert';

import 'package:employeeos/core/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../helpers/fake_supabase.dart';

void main() {
  group('AuthRepository.signIn', () {
    test('maps server AuthException to AuthFailure with server message',
        () async {
      final repo = AuthRepository(fakeSupabaseClient((_) async => jsonResponse(
            {'error': 'invalid_grant', 'msg': 'Invalid login credentials'},
            400,
          )));
      await expectLater(
        repo.signIn(email: 'a@b.com', password: 'x'),
        throwsA(isA<AuthFailure>().having(
            (e) => e.message, 'message', contains('Invalid login credentials'))),
      );
    });

    test('maps timeout to friendly timeout message', () async {
      final repo = AuthRepository(fakeSupabaseClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        return jsonResponse({});
      }));
      await expectLater(
        repo.signIn(
            email: 'a@b.com',
            password: 'x',
            timeout: const Duration(milliseconds: 10)),
        throwsA(isA<AuthFailure>()
            .having((e) => e.message, 'message', contains('timed out'))),
      );
    });
  });

  group('AuthRepository.signUp', () {
    test('keeps specific message when server returns no user', () async {
      final repo =
          AuthRepository(fakeSupabaseClient((_) async => jsonResponse({})));
      await expectLater(
        repo.signUp(email: 'a@b.com', password: 'secret1'),
        throwsA(isA<AuthFailure>().having((e) => e.message, 'message',
            'Sign-up failed. Please check your details and try again.')),
      );
    });

    test('sends name metadata', () async {
      late Map<String, dynamic> body;
      final repo = AuthRepository(fakeSupabaseClient((req) async {
        body = jsonDecode(req.body) as Map<String, dynamic>;
        return jsonResponse({'id': 'u1', 'aud': 'authenticated'});
      }));
      await repo.signUp(
          email: 'a@b.com', password: 'secret1', firstname: 'A', lastname: 'B');
      expect(body['data'], {
        'first_name': 'A',
        'last_name': 'B',
        'display_name': 'A B',
      });
    });
  });

  group('AuthRepository.changePassword', () {
    test('rejects short password before any network call', () async {
      var called = false;
      final repo = AuthRepository(fakeSupabaseClient((_) async {
        called = true;
        return http.Response('{}', 200);
      }));
      await expectLater(
        repo.changePassword(
            email: 'a@b.com', currentPassword: 'old', newPassword: '123'),
        throwsA(isA<AuthFailure>()),
      );
      expect(called, isFalse);
    });

    test('maps invalid credentials to "Current password is incorrect."',
        () async {
      final repo = AuthRepository(fakeSupabaseClient((_) async => jsonResponse(
            {'error': 'invalid_grant', 'msg': 'Invalid login credentials'},
            400,
          )));
      await expectLater(
        repo.changePassword(
            email: 'a@b.com', currentPassword: 'old', newPassword: '123456'),
        throwsA(isA<AuthFailure>().having(
            (e) => e.message, 'message', 'Current password is incorrect.')),
      );
    });
  });

}
