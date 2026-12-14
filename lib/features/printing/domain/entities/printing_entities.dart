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
    this.receiptMainMessage,
    this.receiptFooter,
    this.receiptAddress,
    this.receiptPhone,
    this.logoPath,
    this.logoSize = 80,
    this.showLogo = true,
    this.timeFormat = '12',
    this.fontSize = 'normal',
    this.dividerStyle = 'dashed',
    this.headerAlign = 'center',
    this.boldShopName = true,
    this.showShopName = true,
    this.showAddress = true,
    this.showPhone = true,
    this.showCustomer = true,
    this.showCashier = true,
    this.showDiscount = true,
    this.showQr = false,
  });

  final String? printerUrl;
  final String? printerName;
  final double labelWidthMm;
  final double labelHeightMm;
  final double receiptWidthMm;
  final String? receiptHeader;
  final String? receiptMainMessage;
  final String? receiptFooter;
  final String? receiptAddress;
  final String? receiptPhone;
  final String? logoPath;
  final double logoSize;
  final bool showLogo;
  final String timeFormat;
  final String fontSize;
  final String dividerStyle;
  final String headerAlign;
  final bool boldShopName;
  final bool showShopName;
  final bool showAddress;
  final bool showPhone;
  final bool showCustomer;
  final bool showCashier;
  final bool showDiscount;
  final bool showQr;

  PrinterConfiguration copyWith({
    String? printerUrl,
    String? printerName,
    double? labelWidthMm,
    double? labelHeightMm,
    double? receiptWidthMm,
    String? receiptHeader,
    String? receiptMainMessage,
    String? receiptFooter,
    String? receiptAddress,
    String? receiptPhone,
    String? logoPath,
    double? logoSize,
    bool? showLogo,
    String? timeFormat,
    String? fontSize,
    String? dividerStyle,
    String? headerAlign,
    bool? boldShopName,
    bool? showShopName,
    bool? showAddress,
    bool? showPhone,
    bool? showCustomer,
    bool? showCashier,
    bool? showDiscount,
    bool? showQr,
  }) =>
      PrinterConfiguration(
        printerUrl: printerUrl ?? this.printerUrl,
        printerName: printerName ?? this.printerName,
        labelWidthMm: labelWidthMm ?? this.labelWidthMm,
        labelHeightMm: labelHeightMm ?? this.labelHeightMm,
        receiptWidthMm: receiptWidthMm ?? this.receiptWidthMm,
        receiptHeader: receiptHeader ?? this.receiptHeader,
        receiptMainMessage:
            receiptMainMessage ?? this.receiptMainMessage,
        receiptFooter: receiptFooter ?? this.receiptFooter,
        receiptAddress: receiptAddress ?? this.receiptAddress,
        receiptPhone: receiptPhone ?? this.receiptPhone,
        logoPath: logoPath ?? this.logoPath,
        logoSize: logoSize ?? this.logoSize,
        showLogo: showLogo ?? this.showLogo,
        timeFormat: timeFormat ?? this.timeFormat,
        fontSize: fontSize ?? this.fontSize,
        dividerStyle: dividerStyle ?? this.dividerStyle,
        headerAlign: headerAlign ?? this.headerAlign,
        boldShopName: boldShopName ?? this.boldShopName,
        showShopName: showShopName ?? this.showShopName,
        showAddress: showAddress ?? this.showAddress,
        showPhone: showPhone ?? this.showPhone,
        showCustomer: showCustomer ?? this.showCustomer,
        showCashier: showCashier ?? this.showCashier,
        showDiscount: showDiscount ?? this.showDiscount,
        showQr: showQr ?? this.showQr,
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
