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
    final logoSize =
        await _database.getSetting(AppConstants.receiptLogoSize);
    return PrinterConfiguration(
      printerUrl: await _database.getSetting(AppConstants.printerUrl),
      printerName: await _database.getSetting(AppConstants.printerName),
      labelWidthMm: double.tryParse(labelWidth ?? '') ?? 50,
      labelHeightMm: double.tryParse(labelHeight ?? '') ?? 30,
      receiptWidthMm: double.tryParse(receiptWidth ?? '') ?? 80,
      receiptHeader: await _database.getSetting(AppConstants.receiptHeader),
      receiptMainMessage:
          await _database.getSetting(AppConstants.receiptMainMessage),
      receiptFooter: await _database.getSetting(AppConstants.receiptFooter),
      receiptAddress:
          await _database.getSetting(AppConstants.receiptAddress),
      receiptPhone: await _database.getSetting(AppConstants.receiptPhone),
      logoPath: await _database.getSetting(AppConstants.receiptLogoPath),
      logoSize: double.tryParse(logoSize ?? '') ?? 80,
      showLogo:
          await _database.getSetting(AppConstants.receiptShowLogo) !=
              'false',
      timeFormat:
          await _database.getSetting(AppConstants.receiptTimeFormat) ??
              '12',
      fontSize:
          await _database.getSetting(AppConstants.receiptFontSize) ??
              'normal',
      dividerStyle:
          await _database.getSetting(AppConstants.receiptDividerStyle) ??
              'dashed',
      headerAlign:
          await _database.getSetting(AppConstants.receiptHeaderAlign) ??
              'center',
      boldShopName:
          await _database.getSetting(AppConstants.receiptBoldShopName) !=
              'false',
      showShopName:
          await _database.getSetting(AppConstants.receiptShowShopName) !=
              'false',
      showAddress:
          await _database.getSetting(AppConstants.receiptShowAddress) !=
              'false',
      showPhone:
          await _database.getSetting(AppConstants.receiptShowPhone) !=
              'false',
      showCustomer: showCustomer != 'false',
      showCashier: showCashier != 'false',
      showDiscount:
          await _database.getSetting(AppConstants.receiptShowDiscount) !=
              'false',
      showQr:
          await _database.getSetting(AppConstants.receiptShowQr) == 'true',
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
      AppConstants.receiptMainMessage,
      configuration.receiptMainMessage ?? '',
    );
    await _database.setSetting(
      AppConstants.receiptFooter,
      configuration.receiptFooter ?? '',
    );
    await _database.setSetting(
      AppConstants.receiptAddress,
      configuration.receiptAddress ?? '',
    );
    await _database.setSetting(
      AppConstants.receiptPhone,
      configuration.receiptPhone ?? '',
    );
    await _database.setSetting(
      AppConstants.receiptLogoPath,
      configuration.logoPath ?? '',
    );
    await _database.setSetting(
      AppConstants.receiptLogoSize,
      configuration.logoSize.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowLogo,
      configuration.showLogo.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptTimeFormat,
      configuration.timeFormat,
    );
    await _database.setSetting(
      AppConstants.receiptFontSize,
      configuration.fontSize,
    );
    await _database.setSetting(
      AppConstants.receiptDividerStyle,
      configuration.dividerStyle,
    );
    await _database.setSetting(
      AppConstants.receiptHeaderAlign,
      configuration.headerAlign,
    );
    await _database.setSetting(
      AppConstants.receiptBoldShopName,
      configuration.boldShopName.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowShopName,
      configuration.showShopName.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowAddress,
      configuration.showAddress.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowPhone,
      configuration.showPhone.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowCustomer,
      configuration.showCustomer.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowCashier,
      configuration.showCashier.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowDiscount,
      configuration.showDiscount.toString(),
    );
    await _database.setSetting(
      AppConstants.receiptShowQr,
      configuration.showQr.toString(),
    );
  }
}
