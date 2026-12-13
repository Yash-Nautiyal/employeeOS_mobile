import 'package:employeeos/core/common/actions/date_time_actions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatDate', () {
    test('yesterday across a month boundary', () {
      expect(
          formatDate(DateTime(2026, 2, 28), DateTime(2026, 3, 1)), 'Yesterday');
    });

    test('yesterday across a year boundary', () {
      expect(formatDate(DateTime(2025, 12, 31), DateTime(2026, 1, 1)),
          'Yesterday');
    });
  });

  group('formatChatListTime', () {
    final now = DateTime(2026, 3, 4, 18);
    test(
        'today shows the time',
        () => expect(
            formatChatListTime(DateTime(2026, 3, 4, 9, 5), now), '9:05 am'));
    test(
        'yesterday across a month boundary',
        () => expect(
            formatChatListTime(
                DateTime(2026, 2, 28, 23), DateTime(2026, 3, 1, 1)),
            'Yesterday'));
    test('within a week shows the weekday',
        () => expect(formatChatListTime(DateTime(2026, 3, 1), now), 'Sun'));
    test(
        'older shows the date',
        () => expect(
            formatChatListTime(DateTime(2025, 12, 25), now), '25/12/25'));
  });

  test('fmtTime handles midnight and noon', () {
    expect(fmtTime(DateTime(2026, 1, 1, 0, 5)), '12:05 am');
    expect(fmtTime(DateTime(2026, 1, 1, 12, 0)), '12:00 pm');
    expect(fmtTime(DateTime(2026, 1, 1, 15, 30)), '3:30 pm');
  });

  group('tryParseDobString', () {
    test('d/m/y',
        () => expect(tryParseDobString('4/5/2000'), DateTime(2000, 5, 4)));
    test('rejects impossible date',
        () => expect(tryParseDobString('31/02/2000'), isNull));
    test('rejects month 13',
        () => expect(tryParseDobString('1/13/2000'), isNull));
  });

  group('ageInYears', () {
    test('before birthday this year', () {
      expect(ageInYears(DateTime(2000, 6, 10), DateTime(2026, 6, 9)), 25);
    });
    test('on birthday', () {
      expect(ageInYears(DateTime(2000, 6, 10), DateTime(2026, 6, 10)), 26);
    });
    test('future birth date', () {
      expect(ageInYears(DateTime(2030, 1, 1), DateTime(2026, 1, 1)), isNull);
    });
  });
}
