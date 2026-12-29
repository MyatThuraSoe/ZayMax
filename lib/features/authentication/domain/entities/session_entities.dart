import 'package:flutter/foundation.dart';

@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.username,
    required this.displayName,
  });
  final String id;
  final String username;
  final String displayName;
}

@immutable
class BusinessSummary {
  const BusinessSummary({
    required this.id,
    required this.name,
    required this.currencyCode,
  });
  final String id;
  final String name;
  final String currencyCode;
}

@immutable
class RoleSummary {
  const RoleSummary({required this.id, required this.name});

  final String id;
  final String name;
}

@immutable
class BranchSummary {
  const BranchSummary({
    required this.id,
    required this.organizationId,
    required this.name,
    required this.isMain,
  });
  final String id;
  final String organizationId;
  final String name;
  final bool isMain;
}
