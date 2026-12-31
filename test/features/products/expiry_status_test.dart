import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/products/domain/services/expiry_status.dart';

void main() {
  final now = DateTime(2026, 6, 15, 18, 30);

  group('ExpiryRules.statusFor', () {
    test('returns none when no expiry date is tracked', () {
      expect(ExpiryRules.statusFor(null, now: now), ExpiryStatus.none);
    });

    test('marks yesterday as expired and today as expiring', () {
      expect(
        ExpiryRules.statusFor(DateTime(2026, 6, 14, 23, 59), now: now),
        ExpiryStatus.expired,
      );
      expect(
        ExpiryRules.statusFor(DateTime(2026, 6, 15), now: now),
        ExpiryStatus.expiring,
      );
    });

    test('treats the 30-day threshold as inclusive and one day later as OK',
        () {
      expect(
        ExpiryRules.statusFor(DateTime(2026, 7, 15), now: now),
        ExpiryStatus.expiring,
      );
      expect(
        ExpiryRules.statusFor(DateTime(2026, 7, 16), now: now),
        ExpiryStatus.ok,
      );
    });

    test('respects a custom within-days window', () {
      expect(
        ExpiryRules.statusFor(
          DateTime(2026, 6, 20),
          now: now,
          withinDays: 7,
        ),
        ExpiryStatus.expiring,
      );
      expect(
        ExpiryRules.statusFor(
          DateTime(2026, 6, 23),
          now: now,
          withinDays: 7,
        ),
        ExpiryStatus.ok,
      );
    });
  });

  test('ExpiryRules.daysUntil counts calendar days', () {
    expect(ExpiryRules.daysUntil(DateTime(2026, 6, 15), now: now), 0);
    expect(ExpiryRules.daysUntil(DateTime(2026, 6, 18), now: now), 3);
    expect(ExpiryRules.daysUntil(DateTime(2026, 6, 14), now: now), -1);
    expect(ExpiryRules.daysUntil(null, now: now), isNull);
  });
}
