@Tags(['database'])
library;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zaymax/core/database/app_database.dart';

void main() {
  late AppDatabase database;

  setUp(() {
    database = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() => database.close());

  test('fresh database creates indexes for report and ledger queries',
      () async {
    const indexesByTable = {
      'sales': 'idx_sales_org_completed_at',
      'sale_items': 'idx_sale_items_sale_id',
      'stock_movements': 'idx_stock_movements_branch_variant_created',
      'barcodes': 'idx_barcodes_code',
      'customer_transactions': 'idx_customer_transactions_customer',
      'orders': 'idx_orders_customer',
      'purchase_items': 'idx_purchase_items_purchase',
      'financial_transactions': 'idx_financial_transactions_org_occurred',
    };

    for (final entry in indexesByTable.entries) {
      final rows = await database
          .customSelect('PRAGMA index_list("${entry.key}")')
          .get();
      final names = rows.map((row) => row.read<String>('name')).toSet();
      expect(names, contains(entry.value), reason: entry.key);
    }
  });
}
