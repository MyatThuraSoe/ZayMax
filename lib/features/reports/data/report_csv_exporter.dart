import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../domain/entities/report_entities.dart';
import '../domain/repositories/report_repository.dart';

class ReportCsvExporter {
  ReportCsvExporter(this._repository, {Directory? outputDirectory})
      : _outputDirectory = outputDirectory;

  final ReportRepository _repository;
  final Directory? _outputDirectory;

  Future<String> export(
    ReportFilter filter, {
    String? outputPath,
    bool includeProfit = true,
    bool includeInventoryValuation = true,
  }) async {
    final csv = await _repository.exportCsv(
      filter,
      includeProfit: includeProfit,
      includeInventoryValuation: includeInventoryValuation,
    );
    final file = outputPath == null
        ? File(
            path.join(
              (_outputDirectory ??
                      await getDownloadsDirectory() ??
                      await getApplicationDocumentsDirectory())
                  .path,
              'zaymax-report-'
              '${DateTime.now().toIso8601String().replaceAll(':', '-')}.csv',
            ),
          )
        : File(outputPath);
    await file.writeAsString('\uFEFF$csv', encoding: utf8);
    return file.path;
  }
}
