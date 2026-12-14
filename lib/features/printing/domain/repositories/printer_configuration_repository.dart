import '../entities/printing_entities.dart';

abstract interface class PrinterConfigurationRepository {
  Future<PrinterConfiguration> load();

  Future<void> save(PrinterConfiguration configuration);
}
