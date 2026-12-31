import 'dart:convert';

import 'package:flutter/foundation.dart';

@immutable
class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.actorUserId,
    required this.actorName,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.occurredAt,
    required this.detailsJson,
    this.branchId,
    this.referenceType,
    this.referenceId,
  });

  final String id;
  final String actorUserId;
  final String actorName;
  final String action;
  final String entityType;
  final String entityId;
  final DateTime occurredAt;
  final String detailsJson;
  final String? branchId;
  final String? referenceType;
  final String? referenceId;

  String get prettyDetails {
    try {
      final value = jsonDecode(detailsJson);
      return const JsonEncoder.withIndent('  ').convert(value);
    } on FormatException {
      return detailsJson;
    }
  }
}
