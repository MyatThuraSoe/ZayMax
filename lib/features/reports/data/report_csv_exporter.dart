import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../domain/entities/report_entities.dart';
import '../domain/repositories/report_repository.dart';

class ReportCsvExporter {
  ReportCsvExporter(this._repository);

  final ReportRepository _repository;

  Future<String> export(ReportFilter filter) async {
    final csv = await _repository.exportCsv(filter);
    final directory = await getDownloadsDirectory() ??
        await getApplicationDocumentsDirectory();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File(
      path.join(directory.path, 'zaymax-report-$timestamp.csv'),
    );
    await file.writeAsString(csv);
    return file.path;
  }
}
