import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../errors/app_failure.dart';
import '../utils/result.dart';

class _PendingUndo {
  Timer? timer;
  Timer? cleanupTimer;
  bool committed = false;
  bool cancelled = false;
  Future<void>? commitFuture;
  Future<Result<void>> Function()? restore;
}

/// Delays destructive soft-deletes for five seconds so the UI can show an
/// optimistic removal with an UNDO action. The commit runs even if the widget
/// that scheduled it has been disposed; only UNDO cancels it.
class UndoController extends Notifier<Set<String>> {
  static const Duration undoWindow = Duration(seconds: 5);

  final Map<String, _PendingUndo> _pending = {};

  Duration get window => undoWindow;

  @override
  Set<String> build() {
    ref.onDispose(() {
      for (final entry in _pending.values) {
        entry.timer?.cancel();
        entry.cleanupTimer?.cancel();
      }
      _pending.clear();
    });
    return const <String>{};
  }

  void scheduleDelete({
    required String key,
    required Future<Result<void>> Function() commit,
    Future<Result<void>> Function()? restore,
    void Function(AppFailure failure)? onCommitFailure,
  }) {
    if (_pending.containsKey(key)) return;
    final entry = _PendingUndo()..restore = restore;
    _pending[key] = entry;
    state = {...state, key};
    entry.timer = Timer(window, () async {
      if (entry.cancelled) return;
      entry.committed = true;
      final future = commit();
      entry.commitFuture = future;
      final result = await future;
      if (entry.cancelled) return;
      result.fold(
        (failure) {
          _pending.remove(key);
          state = {...state}..remove(key);
          onCommitFailure?.call(failure);
        },
        (_) {
          // Keep the entry briefly so UNDO pressed at the boundary can still
          // restore after the commit completed.
          state = {...state}..remove(key);
          entry.cleanupTimer = Timer(const Duration(seconds: 1), () {
            _pending.remove(key);
          });
        },
      );
    });
  }

  Future<void> undo(String key) async {
    final entry = _pending.remove(key);
    state = {...state}..remove(key);
    if (entry == null) return;
    entry.cancelled = true;
    entry.timer?.cancel();
    entry.cleanupTimer?.cancel();
    if (!entry.committed) return;
    await entry.commitFuture;
    await entry.restore?.call();
  }
}

final undoControllerProvider =
    NotifierProvider<UndoController, Set<String>>(UndoController.new);

/// Shows the optimistic-delete snackbar for a scheduled soft-delete.
void showUndoDeleteSnackBar({
  required BuildContext context,
  required WidgetRef ref,
  required String key,
  required String message,
  required Future<Result<void>> Function() commit,
  Future<Result<void>> Function()? restore,
}) {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  final controller = ref.read(undoControllerProvider.notifier);
  controller.scheduleDelete(
    key: key,
    commit: commit,
    restore: restore,
    onCommitFailure: (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    },
  );
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: controller.window + const Duration(seconds: 1),
      action: SnackBarAction(
        label: l10n.undo,
        onPressed: () {
          controller.undo(key);
        },
      ),
    ),
  );
}
