class Money {
  const Money(this.minorUnits, {this.currencyCode = 'MMK'});

  final int minorUnits;
  final String currencyCode;

  Money operator +(Money other) {
    _checkCurrency(other);
    return Money(minorUnits + other.minorUnits, currencyCode: currencyCode);
  }

  Money operator -(Money other) {
    _checkCurrency(other);
    return Money(minorUnits - other.minorUnits, currencyCode: currencyCode);
  }

  Money multiply(int quantity) =>
      Money(minorUnits * quantity, currencyCode: currencyCode);

  String format() {
    final digits = minorUnits.abs().toString();
    final groups = <String>[];
    for (var end = digits.length; end > 0; end -= 3) {
      final start = (end - 3).clamp(0, end);
      groups.insert(0, digits.substring(start, end));
    }
    final sign = minorUnits < 0 ? '-' : '';
    return currencyCode == 'MMK'
        ? '$sign${groups.join(',')} Ks'
        : '$currencyCode $sign${groups.join(',')}';
  }

  void _checkCurrency(Money other) {
    if (other.currencyCode != currencyCode) {
      throw ArgumentError('Currency mismatch.');
    }
  }
}
