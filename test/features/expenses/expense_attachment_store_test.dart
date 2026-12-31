import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:zaymax/features/expenses/data/expense_attachment_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExpenseAttachmentStore', () {
    final store = ExpenseAttachmentStore();

    test('isImage identifies image extensions correctly', () {
      expect(store.isImage('receipt.png'), isTrue);
      expect(store.isImage('receipt.jpg'), isTrue);
      expect(store.isImage('receipt.jpeg'), isTrue);
      expect(store.isImage('receipt.webp'), isTrue);
      expect(store.isImage('receipt.pdf'), isFalse);
      expect(store.isImage('receipt.txt'), isFalse);
    });

    test('isPdf identifies PDF extension correctly', () {
      expect(store.isPdf('receipt.pdf'), isTrue);
      expect(store.isPdf('receipt.png'), isFalse);
    });

    test('openExternally returns false for missing file', () async {
      final opened = await store.openExternally('/nonexistent/file.pdf');
      expect(opened, isFalse);
    });

    test('maxFileSizeBytes is 10 MB', () {
      expect(ExpenseAttachmentStore.maxFileSizeBytes, 10 * 1024 * 1024);
    });
  });
}
