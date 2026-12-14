import 'package:flutter/foundation.dart';

@immutable
class PrinterConfiguration {
  const PrinterConfiguration({
    this.printerUrl,
    this.printerName,
    this.labelWidthMm = 50,
    this.labelHeightMm = 30,
    this.receiptWidthMm = 80,
    this.receiptHeader,
    this.receiptFooter,
    this.showCustomer = true,
    this.showCashier = true,
  });

  final String? printerUrl;
  final String? printerName;
  final double labelWidthMm;
  final double labelHeightMm;
  final double receiptWidthMm;
  final String? receiptHeader;
  final String? receiptFooter;
  final bool showCustomer;
  final bool showCashier;

  PrinterConfiguration copyWith({
    String? printerUrl,
    String? printerName,
    double? labelWidthMm,
    double? labelHeightMm,
    double? receiptWidthMm,
    String? receiptHeader,
    String? receiptFooter,
    bool? showCustomer,
    bool? showCashier,
  }) =>
      PrinterConfiguration(
        printerUrl: printerUrl ?? this.printerUrl,
        printerName: printerName ?? this.printerName,
        labelWidthMm: labelWidthMm ?? this.labelWidthMm,
        labelHeightMm: labelHeightMm ?? this.labelHeightMm,
        receiptWidthMm: receiptWidthMm ?? this.receiptWidthMm,
        receiptHeader: receiptHeader ?? this.receiptHeader,
        receiptFooter: receiptFooter ?? this.receiptFooter,
        showCustomer: showCustomer ?? this.showCustomer,
        showCashier: showCashier ?? this.showCashier,
      );
}

@immutable
class LabelData {
  const LabelData({
    required this.productName,
    required this.sku,
    required this.barcode,
    required this.sellingPriceMinor,
    this.variantName,
  });

  final String productName;
  final String? variantName;
  final String sku;
  final String barcode;
  final int sellingPriceMinor;
}
