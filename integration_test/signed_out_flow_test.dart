import 'package:employeeos/main.dart' as app;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

/// Runs the real app on a device/simulator without signing in.
/// Signing in is intentionally not automated here: it would hit the live
/// Supabase project.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpFor(WidgetTester tester, Duration d) async {
    final end = DateTime.now().add(d);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<bool> waitFor(WidgetTester tester, Finder f,
      {Duration timeout = const Duration(seconds: 20)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await tester.pump(const Duration(milliseconds: 200));
      if (f.evaluate().isNotEmpty) return true;
    }
    return false;
  }

  testWidgets('signed-out user: home, sign-in page, validation, route guard',
      (tester) async {
    app.main();
    final signInNav = find.widgetWithText(TextButton, 'Sign In');
    final reachedHome = await waitFor(tester, signInNav);
    if (!reachedHome) {
      markTestSkipped('A saved session exists on this device; signed-out '
          'flow not applicable.');
      return;
    }
    expect(tester.takeException(), isNull);

    // Home -> sign-in page.
    await tester.tap(signInNav);
    expect(await waitFor(tester, find.text('Sign in to your account')), isTrue);
    expect(find.text('Forgot password?'), findsOneWidget);

    // Empty credentials are rejected locally before any network call.
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));
    await tester.enterText(fields.at(0), '');
    await tester.enterText(fields.at(1), '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await pumpFor(tester, const Duration(milliseconds: 500));
    await tester.tap(find.text('Sign in'));
    expect(await waitFor(tester, find.text('Enter email and password.')),
        isTrue);
    expect(find.text('Sign in...'), findsNothing,
        reason: 'no sign-in request should start');

    // Deep link into the app while signed out bounces back to /auth.
    final router =
        GoRouter.of(tester.element(find.text('Sign in to your account')));
    router.go('/app/kanban');
    await pumpFor(tester, const Duration(seconds: 2));
    expect(router.routeInformationProvider.value.uri.path, '/auth');
    expect(find.text('Sign in to your account'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
