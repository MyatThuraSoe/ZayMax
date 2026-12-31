import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/stock_counts/domain/services/abc_classification.dart';

void main() {
  group('AbcRules.classify', () {
    test('classifies by cumulative trailing revenue share 70/90', () {
      final result = AbcRules.classify({
        'a1': 700,
        'b1': 200,
        'c1': 100,
      });
      expect(result['a1'], AbcClass.a);
      expect(result['b1'], AbcClass.b);
      expect(result['c1'], AbcClass.c);
    });

    test('boundaries are inclusive at exactly 70% and 90%', () {
      final result = AbcRules.classify({
        'top': 700,
        'mid': 200,
        'tail': 100,
      });
      expect(result['top'], AbcClass.a);
      expect(result['mid'], AbcClass.b);
      // Exactly 100% cumulative at the 90%+ bucket.
      expect(result['tail'], AbcClass.c);
    });

    test('variants with zero revenue are always C even if others are zero', () {
      final result = AbcRules.classify({
        'zero-a': 0,
        'zero-b': 0,
      });
      expect(result.values, everyElement(AbcClass.c));
    });

    test('ties sort by variant id deterministically', () {
      final result = AbcRules.classify({
        'b': 500,
        'a': 500,
      });
      expect(result['a'], AbcClass.a);
      expect(result['b'], AbcClass.c);
    });

    test('empty input returns an empty classification', () {
      expect(AbcRules.classify(const {}), isEmpty);
    });
  });

  group('AbcRules.isDue', () {
    test('variants never counted are due', () {
      expect(
        AbcRules.isDue(
          abcClass: AbcClass.c,
          lastApprovedAt: null,
          now: DateTime(2026, 6, 15),
        ),
        isTrue,
      );
    });

    test('A counts monthly, B quarterly and C yearly', () {
      final now = DateTime(2026, 6, 15);
      expect(
        AbcRules.isDue(
          abcClass: AbcClass.a,
          lastApprovedAt: DateTime(2026, 6, 1),
          now: now,
        ),
        isFalse,
      );
      expect(
        AbcRules.isDue(
          abcClass: AbcClass.a,
          lastApprovedAt: DateTime(2026, 5, 31),
          now: now,
        ),
        isTrue,
      );
      expect(
        AbcRules.isDue(
          abcClass: AbcClass.b,
          lastApprovedAt: DateTime(2026, 4, 10),
          now: now,
        ),
        isFalse,
      );
      expect(
        AbcRules.isDue(
          abcClass: AbcClass.b,
          lastApprovedAt: DateTime(2026, 3, 31),
          now: now,
        ),
        isTrue,
      );
      expect(
        AbcRules.isDue(
          abcClass: AbcClass.c,
          lastApprovedAt: DateTime(2026, 1, 2),
          now: now,
        ),
        isFalse,
      );
      expect(
        AbcRules.isDue(
          abcClass: AbcClass.c,
          lastApprovedAt: DateTime(2025, 12, 31),
          now: now,
        ),
        isTrue,
      );
    });
  });
}
