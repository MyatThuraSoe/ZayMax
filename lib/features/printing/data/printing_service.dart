import 'dart:typed_data';
import 'dart:io';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/utils/money.dart';
import '../../sales/domain/entities/sales_entities.dart';
import '../domain/entities/printing_entities.dart';
import '../domain/repositories/printer_configuration_repository.dart';

class PrintingService {
  PrintingService(this._configurationRepository);

  final PrinterConfigurationRepository _configurationRepository;

  Future<bool> printLabel(LabelData data) async {
    final configuration = await _configurationRepository.load();
    final format = PdfPageFormat(
      configuration.labelWidthMm * PdfPageFormat.mm,
      configuration.labelHeightMm * PdfPageFormat.mm,
      marginAll: 2 * PdfPageFormat.mm,
    );
    return _print(
      name: 'ZayMax label',
      format: format,
      configuration: configuration,
      onLayout: (pageFormat) => _labelPdf(data, pageFormat),
    );
  }

  Future<bool> printReceipt(
    SaleReceipt receipt, {
    Uint8List? rasterImage,
    double? imageAspectRatio,
  }) async {
    final configuration = await _configurationRepository.load();
    final receiptName = 'ZayMax receipt ${receipt.sale.receiptNumber}';
    if (!requiresMyanmarRaster(receipt, configuration)) {
      final format = PdfPageFormat(
        configuration.receiptWidthMm * PdfPageFormat.mm,
        297 * PdfPageFormat.mm,
        marginAll: 6 * PdfPageFormat.mm,
      );
      return _print(
        name: receiptName,
        format: format,
        configuration: configuration,
        onLayout: (pageFormat) =>
            _receiptPdf(receipt, pageFormat, configuration),
      );
    }
    if (rasterImage == null ||
        rasterImage.isEmpty ||
        imageAspectRatio == null ||
        !imageAspectRatio.isFinite ||
        imageAspectRatio <= 0) {
      throw StateError('Myanmar receipts must be rendered before printing.');
    }

    final width = configuration.receiptWidthMm * PdfPageFormat.mm;
    final format = PdfPageFormat(width, width * imageAspectRatio, marginAll: 0);
    return _print(
      name: receiptName,
      format: format,
      configuration: configuration,
      onLayout: (pageFormat) => _rasterReceiptPdf(
        rasterImage,
        pageFormat,
        qrData: configuration.showQr ? receipt.sale.receiptNumber : null,
      ),
    );
  }

  bool requiresMyanmarRaster(
    SaleReceipt receipt,
    PrinterConfiguration configuration,
  ) {
    final text = [
      receipt.organizationName,
      receipt.branchName,
      receipt.cashierName,
      receipt.customerName,
      receipt.note,
      configuration.receiptHeader,
      configuration.receiptMainMessage,
      configuration.receiptFooter,
      configuration.receiptAddress,
      configuration.receiptPhone,
      ...receipt.lines.map((line) => line.displayName),
    ].whereType<String>().join(' ');
    return RegExp(r'[\u1000-\u109F\uA9E0-\uA9FF\uAA60-\uAA7F]').hasMatch(text);
  }

  Future<Uint8List> _rasterReceiptPdf(
    Uint8List rasterImage,
    PdfPageFormat format, {
    String? qrData,
  }) async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            pw.Positioned.fill(
              child: pw.Image(
                pw.MemoryImage(rasterImage),
                fit: pw.BoxFit.fill,
              ),
            ),
            if (qrData != null)
              pw.Positioned(
                bottom: 0,
                left: (format.availableWidth - 70) / 2,
                child: pw.BarcodeWidget(
                  data: qrData,
                  barcode: pw.Barcode.qrCode(),
                  width: 70,
                  height: 70,
                  drawText: false,
                ),
              ),
          ],
        ),
      ),
    );
    return document.save();
  }

  Future<bool> _print({
    required String name,
    required PdfPageFormat format,
    required PrinterConfiguration configuration,
    required LayoutCallback onLayout,
  }) async {
    if (configuration.printerUrl != null &&
        configuration.printerUrl!.isNotEmpty) {
      return await Printing.directPrintPdf(
        printer: Printer(
          url: configuration.printerUrl!,
          name: configuration.printerName ?? 'ZayMax printer',
        ),
        onLayout: onLayout,
        name: name,
        format: format,
        dynamicLayout: false,
        usePrinterSettings: true,
      );
    }
    return Printing.layoutPdf(
      onLayout: onLayout,
      name: name,
      format: format,
      dynamicLayout: false,
      usePrinterSettings: true,
    );
  }

  Future<Uint8List> _labelPdf(
    LabelData data,
    PdfPageFormat format,
  ) async {
    final document = pw.Document();
    document.addPage(
      pw.Page(
        pageFormat: format,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              data.productName,
              style: const pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (data.variantName != null && data.variantName!.trim().isNotEmpty)
              pw.Text(
                data.variantName!,
                style: const pw.TextStyle(fontSize: 9),
              ),
            pw.SizedBox(height: 4),
            pw.BarcodeWidget(
              data: data.barcode,
              barcode: pw.Barcode.code128(),
              width: format.availableWidth * 0.9,
              height: 26,
            ),
            pw.Text(data.sku, style: const pw.TextStyle(fontSize: 8)),
            pw.Text(
              Money(data.sellingPriceMinor).format(),
              style: const pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
    return document.save();
  }

  Future<Uint8List> _receiptPdf(
    SaleReceipt receipt,
    PdfPageFormat format,
    PrinterConfiguration configuration,
  ) async {
    final document = pw.Document();
    final sale = receipt.sale;
    final header = configuration.receiptHeader;
    final mainMessage = configuration.receiptMainMessage;
    final footer = configuration.receiptFooter;
    final fontScale = switch (configuration.fontSize) {
      'small' => 0.85,
      'large' => 1.15,
      _ => 1.0,
    };
    final dividerStyle = switch (configuration.dividerStyle) {
      'solid' => pw.BorderStyle.solid,
      'dotted' => pw.BorderStyle.dotted,
      'none' => pw.BorderStyle.none,
      _ => pw.BorderStyle.dashed,
    };
    final headerAlign = switch (configuration.headerAlign) {
      'left' => pw.TextAlign.left,
      'right' => pw.TextAlign.right,
      _ => pw.TextAlign.center,
    };
    final logo = await _loadLogo(configuration.logoPath);
    document.addPage(
      pw.Page(
        pageFormat: format,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (configuration.showLogo && logo != null)
              pw.Center(
                child: pw.Image(
                  logo,
                  height: configuration.logoSize,
                  fit: pw.BoxFit.contain,
                ),
              ),
            if (configuration.showShopName)
              pw.Text(
                receipt.organizationName,
                textAlign: headerAlign,
                style: pw.TextStyle(
                  fontSize: 16 * fontScale,
                  fontWeight: configuration.boldShopName
                      ? pw.FontWeight.bold
                      : pw.FontWeight.normal,
                ),
              ),
            if (header != null && header.trim().isNotEmpty)
              pw.Text(
                header.trim(),
                textAlign: headerAlign,
                style: pw.TextStyle(fontSize: 10 * fontScale),
              ),
            if (configuration.showAddress &&
                configuration.receiptAddress != null &&
                configuration.receiptAddress!.trim().isNotEmpty)
              pw.Text(
                configuration.receiptAddress!.trim(),
                textAlign: headerAlign,
                style: pw.TextStyle(fontSize: 9 * fontScale),
              ),
            if (configuration.showPhone &&
                configuration.receiptPhone != null &&
                configuration.receiptPhone!.trim().isNotEmpty)
              pw.Text(
                configuration.receiptPhone!.trim(),
                textAlign: headerAlign,
                style: pw.TextStyle(fontSize: 9 * fontScale),
              ),
            pw.Center(
              child: pw.Text(
                receipt.branchName,
                style: pw.TextStyle(fontSize: 9 * fontScale),
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text(
              'Receipt: ${sale.receiptNumber}',
              style: pw.TextStyle(fontSize: 9 * fontScale),
            ),
            pw.Text(
              'Date: ${_formatDate(sale.completedAt, configuration.timeFormat)}',
              style: pw.TextStyle(fontSize: 9 * fontScale),
            ),
            if (configuration.showCashier)
              pw.Text(
                'Cashier: ${receipt.cashierName}',
                style: pw.TextStyle(fontSize: 9 * fontScale),
              ),
            if (configuration.showCustomer)
              pw.Text(
                'Customer: ${receipt.customerName ?? 'Walk-in'}',
                style: pw.TextStyle(fontSize: 9 * fontScale),
              ),
            if (mainMessage != null && mainMessage.trim().isNotEmpty)
              pw.Text(
                mainMessage.trim(),
                style: pw.TextStyle(fontSize: 9 * fontScale),
              ),
            pw.Divider(borderStyle: dividerStyle),
            for (final line in receipt.lines)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 2),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        '${line.displayName} × ${line.quantity}',
                        style: pw.TextStyle(fontSize: 9 * fontScale),
                      ),
                    ),
                    pw.Text(
                      Money(line.lineTotalMinor).format(),
                      style: pw.TextStyle(fontSize: 9 * fontScale),
                    ),
                  ],
                ),
              ),
            pw.Divider(borderStyle: dividerStyle),
            _receiptRow(
              'Subtotal',
              sale.subtotalMinor,
              fontScale: fontScale,
            ),
            if (configuration.showDiscount && sale.discountMinor > 0)
              _receiptRow(
                'Discount',
                -sale.discountMinor,
                fontScale: fontScale,
              ),
            _receiptRow(
              'Total',
              sale.totalMinor,
              bold: true,
              fontScale: fontScale,
            ),
            _receiptRow(
              'Cash',
              sale.amountPaidMinor,
              fontScale: fontScale,
            ),
            _receiptRow(
              'Change',
              sale.changeMinor,
              fontScale: fontScale,
            ),
            if (configuration.showQr)
              pw.Center(
                child: pw.BarcodeWidget(
                  data: sale.receiptNumber,
                  barcode: pw.Barcode.qrCode(),
                  width: 70,
                  height: 70,
                  drawText: false,
                ),
              ),
            pw.SizedBox(height: 12),
            pw.Center(
              child: pw.Text(
                footer == null || footer.trim().isEmpty
                    ? 'Thank you for your purchase'
                    : footer.trim(),
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
          ],
        ),
      ),
    );
    return document.save();
  }

  Future<pw.ImageProvider?> _loadLogo(String? path) async {
    if (path == null || path.trim().isEmpty) return null;
    final file = File(path);
    if (!await file.exists()) return null;
    return pw.MemoryImage(await file.readAsBytes());
  }

  String _formatDate(DateTime value, String timeFormat) {
    final hour = timeFormat == '24'
        ? value.hour.toString().padLeft(2, '0')
        : (value.hour % 12 == 0 ? 12 : value.hour % 12);
    final minute = value.minute.toString().padLeft(2, '0');
    final period = timeFormat == '24' ? '' : (value.hour >= 12 ? ' PM' : ' AM');
    return '${value.year}-${value.month.toString().padLeft(2, '0')}'
        '-${value.day.toString().padLeft(2, '0')} '
        '$hour:$minute$period';
  }

  pw.Widget _receiptRow(
    String label,
    int amountMinor, {
    bool bold = false,
    double fontScale = 1,
  }) =>
      pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: bold
                  ? pw.TextStyle(
                      fontSize: 9 * fontScale,
                      fontWeight: pw.FontWeight.bold,
                    )
                  : pw.TextStyle(fontSize: 9 * fontScale),
            ),
          ),
          pw.Text(
            Money(amountMinor).format(),
            style: bold
                ? pw.TextStyle(
                    fontSize: 9 * fontScale,
                    fontWeight: pw.FontWeight.bold,
                  )
                : pw.TextStyle(fontSize: 9 * fontScale),
          ),
        ],
      );
}
