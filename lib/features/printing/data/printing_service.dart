import 'dart:typed_data';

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

  Future<bool> printReceipt(SaleReceipt receipt) async {
    final configuration = await _configurationRepository.load();
    final format = PdfPageFormat(
      configuration.receiptWidthMm * PdfPageFormat.mm,
      297 * PdfPageFormat.mm,
      marginAll: 6 * PdfPageFormat.mm,
    );
    return _print(
      name: 'ZayMax receipt ${receipt.sale.receiptNumber}',
      format: format,
      configuration: configuration,
      onLayout: (pageFormat) =>
          _receiptPdf(receipt, pageFormat, configuration),
    );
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
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            if (data.variantName != null &&
                data.variantName!.trim().isNotEmpty)
              pw.Text(data.variantName!, style: const pw.TextStyle(fontSize: 9)),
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
              style: pw.TextStyle(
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
    final footer = configuration.receiptFooter;
    document.addPage(
      pw.Page(
        pageFormat: format,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Center(
              child: pw.Text(
                header == null || header.trim().isEmpty
                    ? receipt.organizationName
                    : header.trim(),
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Center(
              child: pw.Text(
                receipt.branchName,
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
            pw.SizedBox(height: 10),
            pw.Text('Receipt: ${sale.receiptNumber}'),
            pw.Text('Date: ${sale.completedAt.toIso8601String()}'),
            if (configuration.showCashier)
              pw.Text('Cashier: ${receipt.cashierName}'),
            if (configuration.showCustomer)
              pw.Text('Customer: ${receipt.customerName ?? 'Walk-in'}'),
            pw.Divider(),
            for (final line in receipt.lines)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 2),
                child: pw.Row(
                  children: [
                    pw.Expanded(
                      child: pw.Text(
                        '${line.displayName} × ${line.quantity}',
                      ),
                    ),
                    pw.Text(Money(line.lineTotalMinor).format()),
                  ],
                ),
              ),
            pw.Divider(),
            _receiptRow('Subtotal', sale.subtotalMinor),
            if (sale.discountMinor > 0)
              _receiptRow('Discount', -sale.discountMinor),
            _receiptRow('Total', sale.totalMinor, bold: true),
            _receiptRow('Cash', sale.amountPaidMinor),
            _receiptRow('Change', sale.changeMinor),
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

  pw.Widget _receiptRow(
    String label,
    int amountMinor, {
    bool bold = false,
  }) =>
      pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(
              label,
              style: bold
                  ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
                  : null,
            ),
          ),
          pw.Text(
            Money(amountMinor).format(),
            style: bold
                ? pw.TextStyle(fontWeight: pw.FontWeight.bold)
                : null,
          ),
        ],
      );
}
