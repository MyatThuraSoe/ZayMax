import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:zaymax/core/undo/undo_service.dart';
import 'package:zaymax/core/utils/result.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('UndoService', () {
    late ProviderContainer container;

    setUp(() {
      container = ProviderContainer();
    });

    tearDown(() {
      container.dispose();
    });

    UndoController _getController() =>
        container.read(undoControllerProvider.notifier);
    Set<String> _getPending() => container.read(undoControllerProvider);

    test('scheduleDelete adds key to pending set', () {
      _getController().scheduleDelete(
        key: 'test-key',
        commit: () async => const Success(null),
      );
      expect(_getPending(), contains('test-key'));
    });

    test('scheduleDelete does not duplicate pending keys', () {
      _getController().scheduleDelete(
        key: 'test-key',
        commit: () async => const Success(null),
      );
      _getController().scheduleDelete(
        key: 'test-key',
        commit: () async => const Success(null),
      );
      expect(_getPending().where((k) => k == 'test-key').length, 1);
    });

    test('undo cancels pending delete before commit', () async {
      var committed = false;
      _getController().scheduleDelete(
        key: 'test-key',
        commit: () async {
          committed = true;
          return const Success(null);
        },
      );
      await _getController().undo('test-key');
      expect(committed, isFalse);
      expect(_getPending(), isNot(contains('test-key')));
    });

    test('undo unknown key is no-op', () async {
      await _getController().undo('unknown-key');
      expect(_getPending(), isEmpty);
    });

    test('window is 5 seconds', () {
      expect(UndoController.undoWindow, const Duration(seconds: 5));
    });
  });
}
