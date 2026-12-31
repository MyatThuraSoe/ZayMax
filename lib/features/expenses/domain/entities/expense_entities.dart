import 'package:flutter/foundation.dart';

@immutable
class ExpenseCategorySummary {
  const ExpenseCategorySummary({
    required this.id,
    required this.name,
    required this.isActive,
  });
  final String id;
  final String name;
  final bool isActive;
}

@immutable
class ExpenseDraft {
  const ExpenseDraft({
    required this.categoryId,
    required this.description,
    required this.amountMinor,
    required this.incurredAt,
    this.paymentMethod = 'cash',
    this.reference,
    this.note,
    required this.idempotencyKey,
  });
  final String categoryId;
  final String description;
  final int amountMinor;
  final DateTime incurredAt;
  final String paymentMethod;
  final String? reference;
  final String? note;
  final String idempotencyKey;
}

@immutable
class ExpenseSummary {
  const ExpenseSummary({
    required this.id,
    required this.categoryName,
    required this.description,
    required this.amountMinor,
    required this.paymentMethod,
    required this.incurredAt,
    required this.createdByName,
  });
  final String id;
  final String categoryName;
  final String description;
  final int amountMinor;
  final String paymentMethod;
  final DateTime incurredAt;
  final String createdByName;
}

@immutable
class ExpenseCategoryDraft {
  const ExpenseCategoryDraft({required this.name});
  final String name;
}
