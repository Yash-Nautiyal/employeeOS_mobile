import 'package:employeeos/core/routing/app_routes/app_redirects.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('appRedirectForPath', () {
    test('sends unresolved auth to splash', () {
      final redirect = appRedirectForPath(
        path: '/app/user',
        isAuthResolving: true,
        isAuthenticated: false,
        isEmployee: false,
      );
      expect(redirect, '/splash');
    });

    test('keeps splash while auth is resolving', () {
      final redirect = appRedirectForPath(
        path: '/splash',
        isAuthResolving: true,
        isAuthenticated: false,
        isEmployee: false,
      );
      expect(redirect, isNull);
    });

    test('splash redirects authenticated users to app user', () {
      final redirect = appRedirectForPath(
        path: '/splash',
        isAuthResolving: false,
        isAuthenticated: true,
        isEmployee: false,
      );
      expect(redirect, '/app/user');
    });

    test('blocks unauthenticated access to app paths', () {
      final redirect = appRedirectForPath(
        path: '/app/recruitment/job-posting',
        isAuthResolving: false,
        isAuthenticated: false,
        isEmployee: false,
      );
      expect(redirect, '/auth');
    });

    test('redirects authenticated user off public entry routes', () {
      final redirect = appRedirectForPath(
        path: '/',
        isAuthResolving: false,
        isAuthenticated: true,
        isEmployee: false,
      );
      expect(redirect, '/app/user');
    });

    test('redirects employee away from recruitment routes', () {
      final redirect = appRedirectForPath(
        path: '/app/recruitment/job-posting/11',
        isAuthResolving: false,
        isAuthenticated: true,
        isEmployee: true,
      );
      expect(redirect, '/app/user');
    });

    // A share that opens the app while signed out waits in ShareCubit; the
    // sheet lives in the /app shell, so these paths decide when it can show.
    test('signed out, a share destination route goes to auth', () {
      for (final path in ['/app/chat', '/app/files', '/app/kanban']) {
        expect(
          appRedirectForPath(
            path: path,
            isAuthResolving: false,
            isAuthenticated: false,
            isEmployee: false,
          ),
          '/auth',
        );
      }
    });

    test('after sign-in the auth page lands in the /app shell', () {
      expect(
        appRedirectForPath(
          path: '/auth',
          isAuthResolving: false,
          isAuthenticated: true,
          isEmployee: false,
        ),
        '/app/user',
      );
    });
  });
}
