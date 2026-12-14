import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/core_providers.dart';
import '../../data/barcode_generator.dart';
import '../../data/printer_configuration_repository_impl.dart';
import '../../data/printing_service.dart';
import '../../domain/entities/printing_entities.dart';
import '../../domain/repositories/printer_configuration_repository.dart';

final printerConfigurationRepositoryProvider =
    Provider<PrinterConfigurationRepository>((ref) {
  return PrinterConfigurationRepositoryImpl(ref.watch(appDatabaseProvider));
});

final printerConfigurationProvider =
    FutureProvider<PrinterConfiguration>((ref) {
  return ref.watch(printerConfigurationRepositoryProvider).load();
});

final printingServiceProvider = Provider<PrintingService>((ref) {
  return PrintingService(ref.watch(printerConfigurationRepositoryProvider));
});

final barcodeGeneratorProvider =
    Provider<BarcodeGenerator>((ref) => const BarcodeGenerator());
