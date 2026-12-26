import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../tool/c500_release_witness_dialog.dart';

const _title = '確認新增正式發票兌獎收入';

void main() {
  testWidgets('matching consent title body button alone is never an action', (t) async {
    var bodyCalls = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: AlertDialog(
      title: const Text(_title),
      content: TextButton(onPressed: () => bodyCalls++, child: const Text('取消')),
      actions: const [],
    ))));
    final expected = expectLater(tapProductionDialogAction('取消', stage: 'V_WIDGET',
      timeout: const Duration(milliseconds: 200),
      pollInterval: const Duration(milliseconds: 20),
    ), throwsA(isA<StateError>().having(
      (e) => e.message, 'message', contains('NOT_RENDERED'),
    )));
    await t.pump(const Duration(milliseconds: 250));
    await expected;
    expect(bodyCalls, 0);
  });

  testWidgets('noncurrent consent dialog behind another route is never tapped', (t) async {
    late BuildContext context;
    var calls = 0;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (value) {
      context = value;
      return const Scaffold();
    })));
    final first = showDialog<bool>(context: context, builder: (dialogContext) =>
      AlertDialog(
        title: const Text(_title),
        actions: [TextButton(onPressed: () {
          calls++;
          Navigator.of(dialogContext).pop(false);
        }, child: const Text('取消'))],
      ));
    await t.pumpAndSettle();
    final second = showDialog<void>(context: context, builder: (_) =>
      const AlertDialog(title: Text('不同對話框')));
    await t.pumpAndSettle();
    final expected = expectLater(tapProductionDialogAction('取消', stage: 'V_WIDGET',
      timeout: const Duration(milliseconds: 200),
      pollInterval: const Duration(milliseconds: 20),
    ), throwsA(isA<StateError>().having(
      (e) => e.message, 'message', contains('NOT_RENDERED'),
    )));
    await t.pump(const Duration(milliseconds: 250));
    await expected;
    expect(calls, 0);
    Navigator.of(context).pop();
    await t.pumpAndSettle();
    await second;
    Navigator.of(context).pop();
    await t.pumpAndSettle();
    await first;
  });

  testWidgets('beforeTap runs once immediately before actual matching action', (t) async {
    late BuildContext context;
    final calls = <String>[];
    await t.pumpWidget(MaterialApp(home: Builder(builder: (value) {
      context = value;
      return const Scaffold();
    })));
    final operation = showDialog<bool>(context: context, builder: (dialogContext) =>
      AlertDialog(
        title: const Text(_title),
        content: TextButton(onPressed: () => calls.add('wrong-body'),
          child: const Text('確認新增正式收入')),
        actions: [FilledButton(onPressed: () {
          calls.add('action');
          Navigator.of(dialogContext).pop(true);
        }, child: const Text('確認新增正式收入'))],
      ));
    await t.pumpAndSettle();
    final action = tapProductionDialogAction('確認新增正式收入', stage: 'V_WIDGET',
      operation: operation, beforeTap: () => calls.add('before'));
    await t.pump();
    await action;
    await t.pumpAndSettle();
    expect(await operation, isTrue);
    expect(calls, ['before', 'action']);
  });

  testWidgets('early successful operation is failure, not silent consent', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold()));
    final expected = expectLater(tapProductionDialogAction('取消', stage: 'V_WIDGET',
      operation: Future<Object?>.value(null),
    ), throwsA(isA<StateError>().having(
      (e) => e.message, 'message', contains('COMPLETED_BEFORE_ACTION'),
    )));
    await t.pump();
    await expected;
  });
}
