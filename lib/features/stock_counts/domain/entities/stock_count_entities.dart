import 'package:flutter/foundation.dart';

import '../services/abc_classification.dart';

enum StockCountStatus {
  draft('draft', 'Draft'),
  counting('counting', 'Counting'),
  submitted('submitted', 'Submitted'),
  approved('approved', 'Approved'),
  rejected('rejected', 'Rejected');

  const StockCountStatus(this.code, this.label);
  final String code;
  final String label;

  static StockCountStatus fromCode(String code) => values.firstWhere(
        (value) => value.code == code,
        orElse: () => StockCountStatus.draft,
      );

  bool get isEditable =>
      this == StockCountStatus.draft || this == StockCountStatus.counting;
  bool get isSubmitted => this == StockCountStatus.submitted;
}

enum StockCountScope {
  all('all', 'All products'),
  category('category', 'Category'),
  abcClass('abc_class', 'ABC class'),
  manual('manual', 'Manual selection');

  const StockCountScope(this.code, this.label);
  final String code;
  final String label;

  static StockCountScope fromCode(String code) => values.firstWhere(
        (value) => value.code == code,
        orElse: () => StockCountScope.all,
      );
}

@immutable
class StockCountLineDetail {
  const StockCountLineDetail({
    required this.id,
    required this.variantId,
    required this.productName,
    required this.sku,
    required this.systemQtySnapshot,
    required this.unitCostMinorSnapshot,
    required this.abcClass,
    this.variantName,
    this.countedQty,
  });

  final String id;
  final String variantId;
  final String productName;
  final String? variantName;
  final String sku;
  final int systemQtySnapshot;
  final int? countedQty;
  final int unitCostMinorSnapshot;
  final AbcClass abcClass;

  bool get isCounted => countedQty != null;
  int? get variance =>
      countedQty == null ? null : countedQty! - systemQtySnapshot;
  bool get hasVariance => variance != null && variance != 0;
  int get varianceValueMinor => (variance ?? 0).abs() * unitCostMinorSnapshot;

  String get displayName => variantName == null || variantName!.trim().isEmpty
      ? productName
      : '$productName - $variantName';

  StockCountLineDetail copyWith({int? countedQty, AbcClass? abcClass}) =>
      StockCountLineDetail(
        id: id,
        variantId: variantId,
        productName: productName,
        variantName: variantName,
        sku: sku,
        systemQtySnapshot: systemQtySnapshot,
        countedQty: countedQty ?? this.countedQty,
        unitCostMinorSnapshot: unitCostMinorSnapshot,
        abcClass: abcClass ?? this.abcClass,
      );
}

@immutable
class StockCountSheetSummary {
  const StockCountSheetSummary({
    required this.id,
    required this.organizationId,
    required this.branchId,
    required this.branchName,
    required this.status,
    required this.scopeType,
    required this.scopeDescription,
    required this.createdBy,
    required this.createdAt,
    required this.lineCount,
    required this.countedLineCount,
    required this.differingLineCount,
    required this.totalVarianceValueMinor,
    this.scopeValue,
    this.createdByName,
    this.submittedByName,
    this.approvedByName,
    this.rejectReason,
    this.submittedAt,
    this.approvedAt,
    this.rejectedAt,
  });

  final String id;
  final String organizationId;
  final String branchId;
  final String branchName;
  final StockCountStatus status;
  final StockCountScope scopeType;
  final String? scopeValue;
  final String scopeDescription;
  final String createdBy;
  final String? createdByName;
  final String? submittedByName;
  final String? approvedByName;
  final String? rejectReason;
  final DateTime createdAt;
  final DateTime? submittedAt;
  final DateTime? approvedAt;
  final DateTime? rejectedAt;
  final int lineCount;
  final int countedLineCount;
  final int differingLineCount;
  final int totalVarianceValueMinor;

  bool get isAllCounted => lineCount > 0 && countedLineCount == lineCount;
}

@immutable
class StockCountSheetDetail {
  const StockCountSheetDetail({
    required this.summary,
    required this.lines,
  });

  final StockCountSheetSummary summary;
  final List<StockCountLineDetail> lines;
}

@immutable
class StockCountDraft {
  const StockCountDraft({
    required this.branchId,
    required this.scopeType,
    required this.scopeDescription,
    this.scopeValue,
    this.variantIds = const [],
  });

  final String branchId;
  final StockCountScope scopeType;
  final String? scopeValue;
  final String scopeDescription;

  /// Required for [StockCountScope.manual].
  final List<String> variantIds;
}

@immutable
class StockCountCountInput {
  const StockCountCountInput({required this.variantId, this.countedQty});
  final String variantId;
  final int? countedQty;
}

@immutable
class StockCountApprovalResult {
  const StockCountApprovalResult({
    required this.adjustedLineCount,
    required this.totalVarianceValueMinor,
    this.driftedVariantLabels = const [],
    this.autoApproved = false,
  });

  /// Lines whose balance actually changed at approval time.
  final int adjustedLineCount;

  /// Absolute snapshot variance value of the sheet.
  final int totalVarianceValueMinor;

  /// Lines where current stock differed from the snapshot when approved.
  final List<String> driftedVariantLabels;
  final bool autoApproved;

  bool get hasDrift => driftedVariantLabels.isNotEmpty;
}
