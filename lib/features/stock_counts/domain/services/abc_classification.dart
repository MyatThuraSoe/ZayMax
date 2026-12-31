enum AbcClass {
  a('A'),
  b('B'),
  c('C');

  const AbcClass(this.code);
  final String code;

  static AbcClass fromCode(String code) => values.firstWhere(
        (value) => value.code == code.toUpperCase(),
        orElse: () => AbcClass.c,
      );
}

abstract final class AbcRules {
  /// Classifies variants by trailing revenue share. Sorted by revenue
  /// descending (ties by variant id); cumulative share up to 70% is A, up to
  /// 90% is B, the remainder C. Variants with zero revenue are always C.
  /// [revenueByVariant] should contain every candidate variant.
  static Map<String, AbcClass> classify(Map<String, int> revenueByVariant) {
    final entries = revenueByVariant.entries.toList()
      ..sort((a, b) {
        final byRevenue = b.value.compareTo(a.value);
        if (byRevenue != 0) return byRevenue;
        return a.key.compareTo(b.key);
      });
    final total = entries.fold<int>(
      0,
      (sum, entry) => sum + (entry.value > 0 ? entry.value : 0),
    );
    final result = <String, AbcClass>{};
    if (total <= 0) {
      for (final entry in entries) {
        result[entry.key] = AbcClass.c;
      }
      return result;
    }
    var cumulative = 0;
    for (final entry in entries) {
      final revenue = entry.value > 0 ? entry.value : 0;
      cumulative += revenue;
      final AbcClass abcClass;
      if (revenue == 0) {
        abcClass = AbcClass.c;
      } else if (cumulative * 100 <= total * 70) {
        abcClass = AbcClass.a;
      } else if (cumulative * 100 <= total * 90) {
        abcClass = AbcClass.b;
      } else {
        abcClass = AbcClass.c;
      }
      result[entry.key] = abcClass;
    }
    return result;
  }

  /// A counts monthly, B quarterly and C yearly since the last approved count.
  static bool isDue({
    required AbcClass abcClass,
    required DateTime? lastApprovedAt,
    required DateTime now,
  }) {
    if (lastApprovedAt == null) return true;
    return switch (abcClass) {
      AbcClass.a =>
        lastApprovedAt.year != now.year || lastApprovedAt.month != now.month,
      AbcClass.b => lastApprovedAt.year != now.year ||
          ((lastApprovedAt.month - 1) ~/ 3) != ((now.month - 1) ~/ 3),
      AbcClass.c => lastApprovedAt.year != now.year,
    };
  }
}
