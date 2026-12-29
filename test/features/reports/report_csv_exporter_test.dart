import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/features/reports/data/report_csv_exporter.dart';
import 'package:zaymax/features/reports/domain/entities/report_entities.dart';
import 'package:zaymax/features/reports/domain/repositories/report_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('CSV export starts with a UTF-8 BOM', () async {
    final exporter = ReportCsvExporter(
      _CsvReportRepository(),
      outputDirectory: Directory.current,
    );
    final filePath = await exporter.export(
      ReportFilter(
        organizationId: 'org-1',
        from: DateTime(2026),
        to: DateTime(2026, 12, 31),
      ),
    );
    final file = File(filePath);

    try {
      final bytes = await file.readAsBytes();
      expect(bytes.take(3), equals([0xEF, 0xBB, 0xBF]));
      expect(bytes.sublist(3), equals(utf8.encode('header\nvalue\n')));
    } finally {
      if (await file.exists()) await file.delete();
    }
  });
}

class _CsvReportRepository implements ReportRepository {
  @override
  Future<String> exportCsv(
    ReportFilter filter, {
    bool includeProfit = true,
    bool includeInventoryValuation = true,
  }) async =>
      'header\nvalue\n';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
