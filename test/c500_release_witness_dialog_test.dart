import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/invoice/invoice_award_formal_income_posting_service.dart';
import 'package:my_finance_app/features/invoice/invoice_award_formal_posting_confirmation.dart';
import 'package:my_finance_app/features/invoice/invoice_award_payout_bookkeeping_contract.dart';
import 'package:my_finance_app/features/invoice/invoice_award_remittance_receipt_evidence.dart';
import '../tool/c500_release_witness_dialog.dart';

const _title = '確認新增正式發票兌獎收入';

void main() {
  testWidgets('actual consent waits for delayed account resolution', (t) async {
    late BuildContext context;
    var postingStarted = 0;
    var databaseCalls = 0;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (value) {
      context = value;
      return const Scaffold(body: Text('取消'));
    })));
    final service = InvoiceAwardFormalIncomePostingService.forIsolatedTest(
      databaseProvider: () async {
        databaseCalls++;
        throw StateError('cancel must not access ledger');
      },
      accountsProvider: () async {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        return const [AccountRecord(
          id: 'release-bank', name: 'Witness bank', type: AccountType.bank,
          initialBalance: 0, sortOrder: 1,
        )];
      },
    );
    final proposal = InvoiceAwardPayoutBookkeepingProposal(
      invoiceIdentity: 'delayed-witness',
      awardPeriodId: '115-05-06',
      prizeTier: 'general-sixth',
      grossAmount: 200,
      localAccountId: 'release-bank',
      externalRemittanceEligibleAt: DateTime.utc(2026, 8, 5, 16),
      officialDatasetFingerprint: 'a' * 64,
      parserRuleVersion: 'release-v24',
    );
    final receipt = InvoiceAwardRemittanceReceiptEvidence(
      proposalKey: proposal.idempotencyKey,
      awardPeriodId: proposal.awardPeriodId,
      localAccountId: proposal.localAccountId,
      prizeTier: proposal.prizeTier,
      grossAmount: proposal.grossAmount,
      officialFingerprint: proposal.officialDatasetFingerprint,
      receivedAtUtc: DateTime.utc(2026, 10, 9),
      confirmedAtUtc: DateTime.utc(2026, 10, 9, 1),
    );
    final operation = InvoiceAwardFormalPostingConfirmation(postingService: service)
        .requestAndPost(
      context: context, proposal: proposal, receipt: receipt,
      nowUtc: () => DateTime.utc(2026, 10, 9, 3),
      authorizationStillValid: () => true,
      onPostingStarted: () => postingStarted++,
    );
    final action = tapProductionDialogAction('取消', stage: 'DELAYED_ACCOUNT',
      operation: operation);
    final expected = expectLater(action, completes);
    for (var i = 0; i < 22; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    await expected;
    await t.pumpAndSettle();
    expect(await operation, isNull);
    expect(postingStarted, 0);
    expect(databaseCalls, 0);
  });

  testWidgets('missing dialog fails at bounded deadline without unrelated tap', (t) async {
    var calls = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: TextButton(
      onPressed: () => calls++,
      child: const Text('取消'),
    ))));
    final action = tapProductionDialogAction('取消', stage: 'CONTROL',
      timeout: const Duration(milliseconds: 200));
    final expected = expectLater(action, throwsA(isA<StateError>().having(
      (e) => e.message, 'message', contains('NOT_RENDERED'))));
    await t.pump(const Duration(milliseconds: 250));
    await expected;
    expect(calls, 0);
  });

  testWidgets('duplicate exact consent actions fail without invoking them', (t) async {
    var calls = 0;
    late BuildContext context;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (value) {
      context = value;
      return const Scaffold();
    })));
    final dialog = showDialog<void>(context: context, builder: (_) => AlertDialog(
      title: const Text(_title),
      actions: [
        TextButton(onPressed: () => calls++, child: const Text('取消')),
        TextButton(onPressed: () => calls++, child: const Text('取消')),
      ],
    ));
    await t.pumpAndSettle();
    final expected = expectLater(tapProductionDialogAction('取消', stage: 'CONTROL'),
      throwsA(isA<StateError>().having((e) => e.message, 'message', contains('AMBIGUOUS'))));
    await t.pump();
    await expected;
    expect(calls, 0);
    Navigator.of(context, rootNavigator: true).pop();
    await t.pumpAndSettle();
    await dialog;
  });

  testWidgets('same-label dialog body cannot stand in for a declared action', (t) async {
    var calls = 0;
    late BuildContext context;
    await t.pumpWidget(MaterialApp(home: Builder(builder: (value) {
      context = value;
      return const Scaffold();
    })));
    final dialog = showDialog<void>(context: context, builder: (_) => AlertDialog(
      title: const Text(_title),
      content: TextButton(onPressed: () => calls++, child: const Text('取消')),
      actions: const [TextButton(onPressed: null, child: Text('取消'))],
    ));
    await t.pumpAndSettle();
    final expected = expectLater(tapProductionDialogAction('取消', stage: 'CONTROL',
      timeout: const Duration(milliseconds: 200)),
      throwsA(isA<StateError>().having((e) => e.message, 'message', contains('NOT_RENDERED'))));
    await t.pump(const Duration(milliseconds: 250));
    await expected;
    expect(calls, 0);
    Navigator.of(context, rootNavigator: true).pop();
    await t.pumpAndSettle();
    await dialog;
  });

  testWidgets('early operation error is exposed rather than masked as missing button', (t) async {
    await t.pumpWidget(const MaterialApp(home: Scaffold()));
    final error = StateError('synthetic early account resolution failure');
    final operation = Future<Object?>.error(error);
    final expected = expectLater(tapProductionDialogAction('取消', stage: 'CONTROL', operation: operation),
      throwsA(same(error)));
    await t.pump();
    await expected;
  });
}
