import 'package:flutter/foundation.dart';

@immutable
class CustomerListItem {
  const CustomerListItem({
    required this.id,
    required this.name,
    required this.isActive,
    required this.balanceMinor,
    required this.orderCount,
    this.phone,
    this.email,
  });

  final String id;
  final String name;
  final String? phone;
  final String? email;
  final bool isActive;
  final int balanceMinor;
  final int orderCount;
}

@immutable
class CustomerDetail {
  const CustomerDetail({
    required this.id,
    required this.name,
    required this.isActive,
    required this.createdAt,
    required this.balanceMinor,
    required this.creditLimitMinor,
    this.phone,
    this.email,
    this.address,
  });

  final String id;
  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final bool isActive;
  final DateTime createdAt;
  final int balanceMinor;
  final int creditLimitMinor;
}

@immutable
class CustomerDraft {
  const CustomerDraft({
    required this.name,
    this.phone,
    this.email,
    this.address,
    this.creditLimitMinor = 0,
  });

  final String name;
  final String? phone;
  final String? email;
  final String? address;
  final int creditLimitMinor;
}

@immutable
class CustomerPaymentDraft {
  const CustomerPaymentDraft({
    required this.branchId,
    required this.amountMinor,
    required this.paymentMethod,
    required this.idempotencyKey,
    this.reference,
  });

  final String branchId;
  final int amountMinor;
  final String paymentMethod;
  final String idempotencyKey;
  final String? reference;
}

@immutable
class CustomerActivity {
  const CustomerActivity({
    required this.id,
    required this.type,
    required this.label,
    required this.amountMinor,
    required this.occurredAt,
    this.referenceId,
  });

  final String id;
  final String type;
  final String label;
  final int amountMinor;
  final DateTime occurredAt;
  final String? referenceId;
}
