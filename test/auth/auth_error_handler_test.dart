import 'package:employeeos/core/auth/auth_error_handler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  tearDown(AuthErrorHandler.clearRetryableErrorFlag);

  group('isRetryableAuthError', () {
    test('AuthException without status code is retryable', () {
      expect(
          AuthErrorHandler.isRetryableAuthError(
              const AuthException('boom'), null),
          isTrue);
    });

    test('401 is not retryable', () {
      expect(
          AuthErrorHandler.isRetryableAuthError(
              const AuthException('jwt expired', statusCode: '401'), null),
          isFalse);
    });

    test('socket exception text is retryable', () {
      expect(
          AuthErrorHandler.isRetryableAuthError(
              Exception('SocketException: failed host lookup'), null),
          isTrue);
    });

  });

  group('isExplicitAuthFailure', () {
    test('403 is explicit failure', () {
      expect(
          AuthErrorHandler.isExplicitAuthFailure(
              const AuthException('forbidden', statusCode: '403')),
          isTrue);
    });

    test('400 invalid refresh token is explicit failure', () {
      expect(
          AuthErrorHandler.isExplicitAuthFailure(const AuthException(
              'Invalid Refresh Token',
              statusCode: '400')),
          isTrue);
    });

  });

  test('handleUnhandledError records retryable errors', () {
    expect(AuthErrorHandler.wasRetryableAuthErrorRecently(), isFalse);
    final handled = AuthErrorHandler.handleUnhandledError(
        const AuthException('offline'), null);
    expect(handled, isTrue);
    expect(AuthErrorHandler.wasRetryableAuthErrorRecently(), isTrue);
    AuthErrorHandler.clearRetryableErrorFlag();
    expect(AuthErrorHandler.wasRetryableAuthErrorRecently(), isFalse);
  });

  test('handleUnhandledError lets explicit failures propagate', () {
    expect(
        AuthErrorHandler.handleUnhandledError(
            const AuthException('revoked', statusCode: '401'), null),
        isFalse);
    expect(AuthErrorHandler.wasRetryableAuthErrorRecently(), isFalse);
  });
}
