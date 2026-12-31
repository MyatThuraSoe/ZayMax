import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_failure.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/utils/result.dart';
import '../../../authentication/presentation/providers/auth_providers.dart';
import '../../data/audit_log_repository_impl.dart';
import '../../domain/entities/audit_log_entities.dart';

final auditLogRepositoryProvider = Provider((ref) {
  return AuditLogRepositoryImpl(ref.watch(appDatabaseProvider));
});

@immutable
class AuditLogFilter {
  const AuditLogFilter({
    this.userId = '',
    this.action = '',
    this.entityType = '',
    this.from,
    this.through,
    this.page = 0,
  });

  final String userId;
  final String action;
  final String entityType;
  final DateTime? from;
  final DateTime? through;
  final int page;

  AuditLogFilter copyWith({
    String? userId,
    String? action,
    String? entityType,
    DateTime? from,
    DateTime? through,
    int? page,
    bool clearDates = false,
  }) =>
      AuditLogFilter(
        userId: userId ?? this.userId,
        action: action ?? this.action,
        entityType: entityType ?? this.entityType,
        from: clearDates ? null : from ?? this.from,
        through: clearDates ? null : through ?? this.through,
        page: page ?? this.page,
      );
}

final auditLogFilterProvider =
    NotifierProvider<AuditLogFilterController, AuditLogFilter>(
  AuditLogFilterController.new,
);

class AuditLogFilterController extends Notifier<AuditLogFilter> {
  @override
  AuditLogFilter build() => const AuditLogFilter();

  void setUser(String value) => state = state.copyWith(userId: value, page: 0);
  void setAction(String value) =>
      state = state.copyWith(action: value, page: 0);
  void setEntity(String value) =>
      state = state.copyWith(entityType: value, page: 0);
  void setDates(DateTime from, DateTime through) => state = state.copyWith(
        from: DateTime(from.year, from.month, from.day),
        through: DateTime(through.year, through.month, through.day + 1),
        page: 0,
      );
  void clearDates() => state = state.copyWith(clearDates: true, page: 0);
  void setPage(int value) => state = state.copyWith(page: value);
  void clear() => state = const AuditLogFilter();
}

const auditLogPageSize = 50;

final auditLogEntriesProvider = StreamProvider<List<AuditLogEntry>>((ref) {
  final session = ref.watch(sessionControllerProvider);
  final organizationId = session.business?.id;
  final filter = ref.watch(auditLogFilterProvider);
  if (organizationId == null) return Stream.value(const []);
  return ref.watch(auditLogRepositoryProvider).watch(
        organizationId: organizationId,
        userId: filter.userId,
        action: filter.action,
        entityType: filter.entityType,
        from: filter.from,
        through: filter.through,
        limit: auditLogPageSize + 1,
        offset: filter.page * auditLogPageSize,
      );
});

class AuditLogActions {
  AuditLogActions(this._ref);
  final Ref _ref;

  Future<Result<int>> purge(int days) async {
    final session = _ref.read(sessionControllerProvider);
    final organizationId = session.business?.id;
    final userId = session.user?.id;
    if (organizationId == null || userId == null) {
      return const FailureResult(UnexpectedFailure('Select a business first.'));
    }
    return _ref.read(auditLogRepositoryProvider).purgeOlderThan(
          organizationId: organizationId,
          ownerUserId: userId,
          days: days,
        );
  }
}

final auditLogActionsProvider = Provider(AuditLogActions.new);
