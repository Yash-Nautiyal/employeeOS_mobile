import 'dart:async';

import 'package:employeeos/core/auth/data/auth_repository.dart';
import 'package:employeeos/view/auth/presentation/cubit/sign_in_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fake_supabase.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.onSignIn)
      : super(fakeSupabaseClient((_) async => jsonResponse({})));

  final Future<void> Function() onSignIn;
  int calls = 0;

  @override
  Future<void> signIn({
    required String email,
    required String password,
    Duration timeout = const Duration(seconds: 15),
  }) {
    calls++;
    return onSignIn();
  }
}

void main() {

  test('emits failure with message', () async {
    final cubit =
        SignInCubit(_FakeAuthRepository(() async => throw AuthFailure('bad')));
    await cubit.signIn(email: 'a@b.com', password: 'x');
    expect(cubit.state,
        const SignInState(status: SignInStatus.failure, errorMessage: 'bad'));
  });

  test('ignores duplicate submit while loading', () async {
    final completer = Completer<void>();
    final repo = _FakeAuthRepository(() => completer.future);
    final cubit = SignInCubit(repo);
    final first = cubit.signIn(email: 'a@b.com', password: 'x');
    await cubit.signIn(email: 'a@b.com', password: 'x');
    completer.complete();
    await first;
    expect(repo.calls, 1);
  });

  test('does not emit after close', () async {
    final completer = Completer<void>();
    final cubit = SignInCubit(_FakeAuthRepository(() => completer.future));
    final pending = cubit.signIn(email: 'a@b.com', password: 'x');
    await cubit.close();
    completer.complete();
    await expectLater(pending, completes);
  });
}
