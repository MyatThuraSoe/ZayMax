import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../domain/entities/printing_entities.dart';
import '../domain/repositories/printer_configuration_repository.dart';

class PrinterConfigurationRepositoryImpl
    implements PrinterConfigurationRepository {
  PrinterConfigurationRepositoryImpl(this._database);

  final AppDatabase _database;

  @override
  Future<PrinterConfiguration> load() async {
    final labelWidth = await _database.getSetting(AppConstants.labelWidthMm);
    final labelHeight = await _database.getSetting(AppConstants.labelHeightMm);
    final receiptWidth =
        await _database.getSetting(AppConstants.receiptWidthMm);
    final showCustomer =
        await _database.getSetting(AppConstants.receiptShowCustomer);
    final showCashier =
        await _database.getSetting(AppConstants.receiptShowCashier);
    return PrinterConfiguration(
      printerUrl: await _database.getSetting(AppConstants.printerUrl),
      printerName: await _database.getSetting(AppConstants.printerName),
      labelWidthMm: double.tryParse(labelWidth ?? '') ?? 50,
      labelHeightMm: double.tryParse(labelHeight ?? '') ?? 30,
      receiptWidthMm: double.tryParse(receiptWidth ?? '') ?? 80,
      receiptHeader: await _database.getSetting(AppConstants.receiptHeader),
      receiptFooter: await _database.getSetting(AppConstants.receiptFooter),
      showCustomer: showCustomer != 'false',
      showCashier: showCashier != 'false',
    );
  }

  @override
  Future<void> save(PrinterConfiguration configuration) async {
    await _database.setSetting(
      AppConstants.printerUrl,
      configuration.printerUrl ?? '',
    );
    await _database.setSetting(
      AppConstants.printerName,
      configuration.printerName ?? '',
    );
    await _database.setSetting(
      AppConstants.labelWidthMm,
      configuration.labelWidthMm.toString(),
    );
    await _database.setSetting(
      AppConstants.labelHeightMm,
      configuration.labelHeightMm.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptWidthMm,
      configuration.receiptWidthMm.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptHeader,
      configuration.receiptHeader ?? '',
    );
    await _database.setSetting(
      AppConstants.receiptFooter,
      configuration.receiptFooter ?? '',
    );
    await _database.setSetting(
      AppConstants.receiptShowCustomer,
      configuration.showCustomer.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowCashier,
      configuration.showCashier.toString(),
    );
  }
}
