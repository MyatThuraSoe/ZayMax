import 'package:flutter/foundation.dart';

enum ShiftStatus {
  open('open', 'Open'),
  closed('closed', 'Closed'),
  forceClosed('force_closed', 'Force closed');

  const ShiftStatus(this.code, this.label);
  final String code;
  final String label;

  static ShiftStatus fromCode(String code) {
    for (final status in values) {
      if (status.code == code) return status;
    }
    throw ArgumentError.value(code, 'code', 'Unknown shift status.');
  }
}

enum DrawerOperationType {
  payIn('pay_in', 'Pay in'),
  payOut('pay_out', 'Pay out');

  const DrawerOperationType(this.code, this.label);
  final String code;
  final String label;
}

@immutable
class ShiftSummary {
  const ShiftSummary({
    required this.id,
    required this.branchId,
    required this.cashierId,
    required this.cashierName,
    required this.status,
    required this.openingFloatMinor,
    required this.toleranceMinorSnapshot,
    required this.blindClose,
    required this.openedAt,
    this.countedCashMinor,
    this.expectedCashMinor,
    this.varianceMinor,
    this.closedAt,
    this.closedByName,
    this.notes,
    this.closeNotes,
    this.forceCloseReason,
  });

  final String id;
  final String branchId;
  final String cashierId;
  final String cashierName;
  final ShiftStatus status;
  final int openingFloatMinor;
  final int toleranceMinorSnapshot;
  final bool blindClose;
  final DateTime openedAt;
  final int? countedCashMinor;
  final int? expectedCashMinor;
  final int? varianceMinor;
  final DateTime? closedAt;
  final String? closedByName;
  final String? notes;
  final String? closeNotes;
  final String? forceCloseReason;

  bool get isOpen => status == ShiftStatus.open;

  bool get overTolerance =>
      varianceMinor != null && varianceMinor!.abs() > toleranceMinorSnapshot;
}

/// Live drawer math for an open shift. All values are integer minor units.
@immutable
class ShiftBreakdown {
  const ShiftBreakdown({
    required this.openingFloatMinor,
    required this.cashSalesMinor,
    required this.cashRefundsMinor,
    required this.accountPaymentsMinor,
    required this.payInsMinor,
    required this.payOutsMinor,
    required this.nonCashSalesMinor,
  });

  final int openingFloatMinor;
  final int cashSalesMinor;

  /// Positive magnitude of cash paid out as refunds (returns + voids).
  final int cashRefundsMinor;
  final int accountPaymentsMinor;
  final int payInsMinor;
  final int payOutsMinor;
  final int nonCashSalesMinor;

  int get expectedCashMinor =>
      openingFloatMinor +
      cashSalesMinor -
      cashRefundsMinor +
      accountPaymentsMinor +
      payInsMinor -
      payOutsMinor;

  static const empty = ShiftBreakdown(
    openingFloatMinor: 0,
    cashSalesMinor: 0,
    cashRefundsMinor: 0,
    accountPaymentsMinor: 0,
    payInsMinor: 0,
    payOutsMinor: 0,
    nonCashSalesMinor: 0,
  );
}

@immutable
class DrawerOperationEntry {
  const DrawerOperationEntry({
    required this.id,
    required this.type,
    required this.amountMinor,
    required this.createdByName,
    required this.createdAt,
    this.note,
  });

  final String id;
  final DrawerOperationType type;
  final int amountMinor;
  final String createdByName;
  final DateTime createdAt;
  final String? note;
}
