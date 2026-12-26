// CI-only consent witness helper. Never imported by production main.
import 'dart:async';
import 'package:flutter/material.dart';

const _consentTitle = '確認新增正式發票兌獎收入';

/// Wait for an actual rendered consent dialog action, never for a fabricated
/// callback. Timeout or an early operation completion is a witness failure.
Future<void> tapProductionDialogAction(
  String label, {
  required String stage,
  void Function()? beforeTap,
  Future<Object?>? operation,
  Duration timeout = const Duration(seconds: 10),
  Duration pollInterval = const Duration(milliseconds: 50),
}) async {
  debugPrint('C500_RELEASE_WITNESS_STAGE $stage action=$label waiting');
  final deadline = Completer<void>();
  final timer = Timer(timeout, deadline.complete);
  var operationCompleted = false;
  Object? operationError;
  StackTrace? operationStack;
  if (operation != null) {
    unawaited(operation.then<void>((_) {
      operationCompleted = true;
    }, onError: (Object error, StackTrace stack) {
      operationCompleted = true;
      operationError = error;
      operationStack = stack;
    }));
  }
  void requirePendingOperation() {
    if (!operationCompleted) return;
    debugPrint('C500_RELEASE_WITNESS_STAGE $stage operation_completed_before_action');
    if (operationError != null) {
      Error.throwWithStackTrace(operationError!, operationStack!);
    }
    throw StateError('PRODUCTION_CONSENT_COMPLETED_BEFORE_ACTION_$label');
  }
  try {
    while (!deadline.isCompleted) {
      WidgetsBinding.instance.scheduleFrame();
      await Future.any<void>([
        WidgetsBinding.instance.endOfFrame,
        deadline.future,
      ]);
      requirePendingOperation();
      if (deadline.isCompleted) break;

      final actions = <ButtonStyleButton>[];
      void inspectDialogs(Element element) {
        final widget = element.widget;
        if (widget is AlertDialog &&
            widget.title is Text &&
            (widget.title as Text).data == _consentTitle) {
          final route = ModalRoute.of(element);
          if (route is! DialogRoute || !route.isCurrent) return;
          final declared = (widget.actions ?? const <Widget>[])
              .whereType<ButtonStyleButton>()
              .where((button) => button.child is Text &&
                  (button.child as Text).data == label)
              .toList();
          void inspectRendered(Element child) {
            final candidate = child.widget;
            if (candidate is ButtonStyleButton &&
                declared.any((action) => identical(action, candidate))) {
              actions.add(candidate);
            }
            child.visitChildElements(inspectRendered);
          }
          element.visitChildElements(inspectRendered);
          return;
        }
        element.visitChildElements(inspectDialogs);
      }
      final root = WidgetsBinding.instance.rootElement;
      if (root != null) inspectDialogs(root);
      if (actions.length > 1) {
        throw StateError('PRODUCTION_CONSENT_BUTTON_AMBIGUOUS_$label');
      }
      if (actions.length == 1 && actions.single.onPressed != null) {
        debugPrint('C500_RELEASE_WITNESS_STAGE $stage action=$label rendered');
        beforeTap?.call();
        actions.single.onPressed!();
        return;
      }
      await Future.any<void>([
        Future<void>.delayed(pollInterval),
        deadline.future,
      ]);
    }
    requirePendingOperation();
    debugPrint('C500_RELEASE_WITNESS_STAGE $stage action=$label timeout');
    throw StateError('PRODUCTION_CONSENT_BUTTON_NOT_RENDERED_$label');
  } finally {
    timer.cancel();
  }
}
