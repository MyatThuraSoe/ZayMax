/// Expiry state of a product variant based on its expiry date.
enum ExpiryStatus {
  none('none', 'No expiry'),
  ok('ok', 'OK'),
  expiring('expiring', 'Expiring soon'),
  expired('expired', 'Expired');

  const ExpiryStatus(this.code, this.label);
  final String code;
  final String label;
}

abstract final class ExpiryRules {
  static const int defaultExpiringDays = 30;

  /// Date-only comparison: expiry today counts as expiring, yesterday as
  /// expired, and dates within [withinDays] inclusive as expiring.
  static ExpiryStatus statusFor(
    DateTime? expiryDate, {
    DateTime? now,
    int withinDays = defaultExpiringDays,
  }) {
    if (expiryDate == null) return ExpiryStatus.none;
    final today = _dateOnly(now ?? DateTime.now());
    final expiry = _dateOnly(expiryDate);
    if (expiry.isBefore(today)) return ExpiryStatus.expired;
    final threshold = today.add(Duration(days: withinDays));
    if (!expiry.isAfter(threshold)) return ExpiryStatus.expiring;
    return ExpiryStatus.ok;
  }

  static int? daysUntil(DateTime? expiryDate, {DateTime? now}) {
    if (expiryDate == null) return null;
    final today = _dateOnly(now ?? DateTime.now());
    final expiry = _dateOnly(expiryDate);
    return expiry.difference(today).inDays;
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);
}
