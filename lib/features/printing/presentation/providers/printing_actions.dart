import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/barcode_generator.dart';
import '../../data/printing_service.dart';
import '../../domain/entities/printing_entities.dart';
import '../../../sales/domain/entities/sales_entities.dart';
import 'printing_providers.dart';

class PrintingActions {
  PrintingActions({
    required BarcodeGenerator barcodeGenerator,
    required PrintingService printingService,
  })  : _barcodeGenerator = barcodeGenerator,
        _printingService = printingService;

  final BarcodeGenerator _barcodeGenerator;
  final PrintingService _printingService;

  String generateBarcode(String seed) => _barcodeGenerator.generateCode(seed);

  Future<bool> printLabel(LabelData data) => _printingService.printLabel(data);

  bool requiresMyanmarRaster(
    SaleReceipt receipt,
    PrinterConfiguration configuration,
  ) =>
      _printingService.requiresMyanmarRaster(receipt, configuration);

  Future<bool> printReceipt(
    SaleReceipt receipt, {
    Uint8List? rasterImage,
    double? imageAspectRatio,
  }) =>
      _printingService.printReceipt(
        receipt,
        rasterImage: rasterImage,
        imageAspectRatio: imageAspectRatio,
      );
}

final printingActionsProvider = Provider<PrintingActions>((ref) {
  return PrintingActions(
    barcodeGenerator: ref.watch(barcodeGeneratorProvider),
    printingService: ref.watch(printingServiceProvider),
  );
});
