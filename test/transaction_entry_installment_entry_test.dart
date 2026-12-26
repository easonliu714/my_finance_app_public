import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/features/account/account_event_record.dart';
import 'package:my_finance_app/features/account/account_providers.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/account/account_store.dart';
import 'package:my_finance_app/features/plan/credit_card_bank_rule_profile.dart';
import 'package:my_finance_app/features/plan/credit_card_installment_providers.dart';
import 'package:my_finance_app/features/plan/credit_card_installment_repository.dart';
import 'package:my_finance_app/features/plan/credit_card_statement_event.dart';
import 'package:my_finance_app/features/transaction/transaction_entry_page.dart';
import 'package:my_finance_app/features/transaction/transaction_providers.dart';
import 'package:my_finance_app/features/transaction/transaction_record.dart';
import 'package:my_finance_app/features/transaction/transaction_store.dart';
import 'package:my_finance_app/features/transaction/transaction_type.dart';

void main() {
  testWidgets('reviewed stable Save returns opt-in receipt only on success',
      (tester) async {
    final store = _FakeTransactionStore();
    String? receipt;
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_testApp(
      MaterialApp(home: Builder(builder: (context) => Scaffold(
        body: TextButton(onPressed: () async {
          receipt = await Navigator.of(context).push<String>(
            MaterialPageRoute<String>(builder: (_) => const TransactionEntryPage(
              seed: TransactionEntrySeed(accountName: '現金',
                reviewedPaymentAccountId: 'cash', stableRecordId: 'voice-receipt',
                amount: 72, requireFinalSave: true, returnSavedRecordId: true),
            )),
          );
        }, child: const Text('open reviewed')),
      ))), transactionStore: store,
      installmentRepository: InMemoryCreditCardInstallmentRepository(),
    ));
    await tester.tap(find.text('open reviewed'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(receipt, isNull);
    expect(store.records, isEmpty);
    await tester.tap(find.text('open reviewed'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(receipt, 'voice-receipt');
    expect(store.records.single.id, 'voice-receipt');
    expect(store.reviewedAccountIds, ['cash']);
  });

  testWidgets('new credit card expense shows textual installment entry and saves before opening sheet', (tester) async {
    final transactionStore = _FakeTransactionStore();
    final installmentRepository = InMemoryCreditCardInstallmentRepository();
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_testApp(
      const MaterialApp(home: TransactionEntryPage()),
      transactionStore: transactionStore,
      installmentRepository: installmentRepository,
    ));
    await tester.pumpAndSettle();

    expect(find.text('分期'), findsNothing);

    await tester.tap(find.widgetWithText(TextButton, '5'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('現金'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('信用卡').last);
    await tester.pumpAndSettle();

    expect(find.text('分期'), findsOneWidget);

    await tester.tap(find.text('分期'));
    await tester.pumpAndSettle();

    expect(transactionStore.records, hasLength(1));
    expect(transactionStore.records.single.accountName, '信用卡');
    expect(transactionStore.records.single.type, TransactionType.expense);
    expect(find.text('轉為信用卡分期'), findsOneWidget);
    expect(find.text('建立分期計畫'), findsOneWidget);
  });
  testWidgets('reviewed credit card draft requires final Save and cannot use installment shortcut',
      (tester) async {
    final store = _FakeTransactionStore();
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_testApp(
      const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
        initialType: TransactionType.expense,
        accountName: '信用卡',
        amount: 72,
        requireFinalSave: true,
      ))),
      transactionStore: store,
      installmentRepository: InMemoryCreditCardInstallmentRepository(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('分期'), findsNothing);
    expect(store.records, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(store.records, hasLength(1));
    expect(store.records.single.accountName, '信用卡');
    expect(store.records.single.amount, 72);
    expect(store.records.single.type, TransactionType.expense);
    expect(find.text('建立分期計畫'), findsNothing);
  });

  testWidgets('reviewed credit card draft discarded before Save creates no transaction',
      (tester) async {
    final store = _FakeTransactionStore();
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_testApp(
      const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
        accountName: '信用卡',
        amount: 72,
        requireFinalSave: true,
      ))),
      transactionStore: store,
      installmentRepository: InMemoryCreditCardInstallmentRepository(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('分期'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(store.records, isEmpty);
  });

  // Reviewed voice-style expense drafts cannot silently fall back to cash.
  for (final scenario in ['missing', 'archived', 'renamed', 'stale-provider']) {
    testWidgets('reviewed draft $scenario payment account blocks Save',
        (tester) async {
      final store = _FakeTransactionStore();
      const cash = AccountRecord(id: 'cash', name: '現金',
          type: AccountType.cash, initialBalance: 1000, sortOrder: 10);
      const card = AccountRecord(id: 'reviewed-card', name: '原付款卡',
          type: AccountType.creditCard, initialBalance: 0, sortOrder: 20);
      final accounts = <AccountRecord>[
        cash,
        if (scenario == 'archived') card.copyWith(isArchived: true),
        if (scenario == 'renamed') card.copyWith(name: '已改名付款卡'),
        if (scenario == 'stale-provider') card,
      ];
      await tester.binding.setSurfaceSize(const Size(430, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_testApp(
        const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
          accountName: '原付款卡',
          amount: 72,
          requireFinalSave: true,
        ))),
        transactionStore: store,
        installmentRepository: InMemoryCreditCardInstallmentRepository(),
        accountStore: _FakeAccountStore(accounts),
      ));
      await tester.pumpAndSettle();
      expect(find.text('原付款卡'), findsOneWidget);
      // Change the backing store without invalidating the loaded provider.
      if (scenario == 'stale-provider') {
        accounts.removeWhere((account) => account.id == card.id);
      }
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.records, isEmpty);
      expect(find.byType(TransactionEntryPage), findsOneWidget);
      expect(find.textContaining('草稿帳戶已變更或無效'), findsOneWidget);
    });
  }

  testWidgets('reviewed draft can explicitly replace a missing payment account',
      (tester) async {
    final store = _FakeTransactionStore();
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_testApp(
      const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
        accountName: '已不存在的付款卡',
        amount: 72,
        requireFinalSave: true,
      ))),
      transactionStore: store,
      installmentRepository: InMemoryCreditCardInstallmentRepository(),
    ));
    await tester.pumpAndSettle();
    expect(find.text('已不存在的付款卡'), findsOneWidget);
    await tester.tap(find.text('已不存在的付款卡'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('現金').last);
    await tester.pumpAndSettle();
    expect(store.records, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pumpAndSettle();
    expect(store.records, hasLength(1));
    expect(store.records.single.accountName, '現金');
    expect(store.records.single.amount, 72);
  });

  for (final scenario in ['replacement', 'stale-provider', 'valid', 'reselect']) {
    testWidgets('reviewed identity $scenario uses confirmed payment account ID',
        (tester) async {
      final store = _FakeTransactionStore();
      const original = AccountRecord(id: 'original', name: '原付款卡',
          type: AccountType.creditCard, initialBalance: 0, sortOrder: 20);
      const cash = AccountRecord(id: 'cash', name: '現金',
          type: AccountType.cash, initialBalance: 1000, sortOrder: 10);
      final replacement = original.copyWith(id: 'replacement');
      final accounts = <AccountRecord>[
        cash,
        if (scenario == 'replacement' || scenario == 'reselect')
          replacement
        else
          original,
      ];
      await tester.binding.setSurfaceSize(const Size(430, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_testApp(
        const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
          accountName: '原付款卡',
          reviewedPaymentAccountId: 'original',
          amount: 72,
          requireFinalSave: true,
        ))),
        transactionStore: store,
        installmentRepository: InMemoryCreditCardInstallmentRepository(),
        accountStore: _FakeAccountStore(accounts),
      ));
      await tester.pumpAndSettle();
      if (scenario == 'stale-provider') {
        accounts[1] = replacement;
      }
      if (scenario == 'reselect') {
        await tester.tap(find.text('原付款卡'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('原付款卡').last);
        await tester.pumpAndSettle();
      }
      expect(store.records, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (scenario == 'valid' || scenario == 'reselect') {
        expect(store.records, hasLength(1));
        expect(store.records.single.accountName, '原付款卡');
        expect(store.records.single.amount, 72);
        expect(store.reviewedAccountIds, [scenario == 'reselect' ? 'replacement' : 'original']);
      } else {
        expect(store.records, isEmpty);
        expect(find.textContaining('草稿付款帳戶身分已變更'), findsOneWidget);
        expect(store.reviewedAccountIds, isEmpty);
      }
    });
  }

  testWidgets('reviewed stable draft replay does not invoke formal writer',
      (tester) async {
    final store = _FakeTransactionStore();
    final existing = TransactionRecord(
      id: 'voice-replay-fixture',
      type: TransactionType.expense,
      amount: 72,
      category: '早餐',
      occurredAt: DateTime(2026, 12, 12),
      accountName: '現金',
      memberName: '自己',
      merchantName: '',
      tagName: '',
      note: '',
    );
    store.records.add(existing);
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_testApp(
      const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
        accountName: '現金',
        reviewedPaymentAccountId: 'cash',
        stableRecordId: 'voice-replay-fixture',
        amount: 70,
        requireFinalSave: true,
      ))),
      transactionStore: store,
      installmentRepository: InMemoryCreditCardInstallmentRepository(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.records, [existing]);
    expect(store.reviewedAccountIds, isEmpty);
    expect(find.textContaining('此草稿已建立交易'), findsOneWidget);
    expect(find.byType(TransactionEntryPage), findsOneWidget);
  });

  testWidgets('reviewed writer replay after preflight never shows save success',
      (tester) async {
    final store = _FakeTransactionStore()..replayAtReviewedWrite = true;
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_testApp(
      const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
        accountName: '現金',
        reviewedPaymentAccountId: 'cash',
        stableRecordId: 'voice-race',
        amount: 72,
        requireFinalSave: true,
      ))),
      transactionStore: store,
      installmentRepository: InMemoryCreditCardInstallmentRepository(),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '保存'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.reviewedAccountIds, ['cash']);
    expect(store.records, isEmpty);
    expect(find.textContaining('此草稿已建立交易'), findsOneWidget);
    expect(find.text('已保存記帳'), findsNothing);
    expect(find.byType(TransactionEntryPage), findsOneWidget);
  });

  // A reload opened from account details is bound to that account ID.
  for (final scenario in ['missing', 'archived', 'renamed', 'replacement', 'valid']) {
    testWidgets('reload destination $scenario preserves identity on save',
        (tester) async {
      final store = _FakeTransactionStore();
      const bank = AccountRecord(id: 'bank', name: '銀行帳戶',
          type: AccountType.bank, initialBalance: 1000, sortOrder: 10);
      const wallet = AccountRecord(id: 'wallet', name: '原儲值卡',
          type: AccountType.storedValue, initialBalance: 0, sortOrder: 20);
      const other = AccountRecord(id: 'other', name: '其他儲值卡',
          type: AccountType.eWallet, initialBalance: 0, sortOrder: 30);
      final accounts = <AccountRecord>[
        bank, other,
        if (scenario == 'valid') wallet,
        if (scenario == 'archived') wallet.copyWith(isArchived: true),
        if (scenario == 'renamed') wallet.copyWith(name: '已改名儲值卡'),
        if (scenario == 'replacement') wallet.copyWith(id: 'replacement'),
      ];
      await tester.binding.setSurfaceSize(const Size(430, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_testApp(
        const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
          initialType: TransactionType.transfer,
          fromAccountName: '銀行帳戶',
          toAccountName: '原儲值卡',
          requiredTopUpDestinationId: 'wallet',
          amount: 50,
        ))),
        transactionStore: store,
        installmentRepository: InMemoryCreditCardInstallmentRepository(),
        accountStore: _FakeAccountStore(accounts),
      ));
      await tester.pumpAndSettle();
      expect(find.text('原儲值卡'), findsOneWidget);
      expect(store.records, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (scenario == 'valid') {
        expect(store.records, hasLength(1));
        expect(store.records.single.fromAccountName, '銀行帳戶');
        expect(store.records.single.toAccountName, '原儲值卡');
        expect(store.records.single.amount, 50);
      } else {
        expect(store.records, isEmpty);
        expect(find.byType(TransactionEntryPage), findsOneWidget);
        expect(find.textContaining('儲值帳戶已變更或無效'), findsOneWidget);
      }
    });
  }

  // Two distinct legal (name, suffix) pairs render the same ledger key.
  const collidingAccounts = [
    AccountRecord(id: 'literal', name: '銀行・1234',
        type: AccountType.creditCard, initialBalance: 0, sortOrder: 10),
    AccountRecord(id: 'composed', name: '銀行', suffix: '1234',
        type: AccountType.bank, initialBalance: 0, sortOrder: 20),
    AccountRecord(id: 'cash', name: '現金',
        type: AccountType.cash, initialBalance: 0, sortOrder: 30),
  ];

  for (final type in [TransactionType.expense, TransactionType.transfer]) {
    testWidgets('ambiguous account blocks ${type.name} explicit save',
        (tester) async {
      final store = _FakeTransactionStore();
      await tester.binding.setSurfaceSize(const Size(430, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_testApp(
        MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
          initialType: type,
          accountName: type == TransactionType.expense ? '銀行・1234' : '現金',
          fromAccountName: type == TransactionType.transfer ? '現金' : null,
          toAccountName: type == TransactionType.transfer ? '銀行・1234' : null,
          amount: 5,
        ))),
        transactionStore: store,
        installmentRepository: InMemoryCreditCardInstallmentRepository(),
        accountStore: _FakeAccountStore(collidingAccounts.toList()),
      ));
      await tester.pumpAndSettle();
      expect(store.records, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, '保存'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(store.records, isEmpty);
      expect(find.byType(TransactionEntryPage), findsOneWidget);
      expect(find.textContaining('帳戶名稱識別不唯一'), findsOneWidget);
    });
  }

  testWidgets('ambiguous credit card blocks installment entry write',
      (tester) async {
    final store = _FakeTransactionStore();
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_testApp(
      const MaterialApp(home: TransactionEntryPage(seed: TransactionEntrySeed(
        accountName: '銀行・1234', amount: 5,
      ))),
      transactionStore: store,
      installmentRepository: InMemoryCreditCardInstallmentRepository(),
      accountStore: _FakeAccountStore(collidingAccounts.toList()),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('分期'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(store.records, isEmpty);
    expect(find.textContaining('帳戶名稱識別不唯一'), findsOneWidget);
    expect(find.text('建立分期計畫'), findsNothing);
  });
}

Widget _testApp(Widget child, {required _FakeTransactionStore transactionStore, required CreditCardInstallmentRepository installmentRepository, _FakeAccountStore? accountStore}) {
  return ProviderScope(
    overrides: [
      transactionStoreProvider.overrideWithValue(transactionStore),
      accountStoreProvider.overrideWithValue(accountStore ?? _FakeAccountStore.defaultAccounts()),
      creditCardInstallmentRepositoryProvider.overrideWithValue(installmentRepository),
    ],
    child: child,
  );
}

class _FakeTransactionStore
    implements TransactionStore, ReviewedPaymentTransactionStore {
  final List<TransactionRecord> records = [];
  final List<String> reviewedAccountIds = [];
  bool replayAtReviewedWrite = false;

  @override
  Future<void> insertReviewedExpense(
    TransactionRecord record, {
    required String expectedAccountId,
  }) async {
    reviewedAccountIds.add(expectedAccountId);
    if (replayAtReviewedWrite) throw const ReviewedDraftAlreadyRecorded();
    await insert(record);
  }

  @override
  Future<void> insert(TransactionRecord record) async {
    records.add(record);
  }

  @override
  Future<void> update(TransactionRecord record) async {
    final index = records.indexWhere((item) => item.id == record.id);
    if (index >= 0) records[index] = record;
  }

  @override
  Future<void> deleteById(String id) async {
    records.removeWhere((record) => record.id == id);
  }

  @override
  Future<void> deleteByRepaymentGroupId(String repaymentGroupId) async {
    records.removeWhere((record) => record.repaymentGroupId == repaymentGroupId);
  }

  @override
  Future<void> deleteLoanRepaymentCluster(TransactionRecord record) async {
    records.removeWhere((item) => item.id == record.id);
  }

  @override
  Future<List<TransactionRecord>> listRecent({int limit = 50}) async => records.take(limit).toList();

  @override
  Future<double> monthlyIncome(DateTime month) async => records.where((record) => record.type == TransactionType.income).fold<double>(0, (sum, record) => sum + record.amount);

  @override
  Future<double> monthlyExpense(DateTime month) async => records.where((record) => record.type == TransactionType.expense).fold<double>(0, (sum, record) => sum + record.amount);
}

class _FakeAccountStore implements AccountStore {
  _FakeAccountStore(this.accounts);

  factory _FakeAccountStore.defaultAccounts() {
    return _FakeAccountStore(const [
      AccountRecord(id: 'cash', name: '現金', type: AccountType.cash, initialBalance: 0, sortOrder: 10),
      AccountRecord(id: 'credit-card', name: '信用卡', type: AccountType.creditCard, initialBalance: 0, sortOrder: 20),
      AccountRecord(id: 'bank', name: '銀行帳戶', type: AccountType.bank, initialBalance: 0, sortOrder: 30),
      AccountRecord(id: 'ipass-money', name: '一卡通 Money', type: AccountType.eWallet, initialBalance: 0, sortOrder: 40),
    ]);
  }

  final List<AccountRecord> accounts;
  final List<AccountEventRecord> events = [];
  final List<TransactionRecord> transactions = [];
  final List<CreditCardStatementEvent> statementEvents = [];
  final List<CreditCardBankRuleProfile> bankRuleProfiles = [];
  final Map<String, String?> bankRuleAssignments = {};

  @override
  Future<List<AccountRecord>> listAccounts({bool includeArchived = false}) async => accounts.where((account) => includeArchived || !account.isArchived).toList();

  @override
  Future<void> upsertAccount(AccountRecord account) async {
    final index = accounts.indexWhere((item) => item.id == account.id);
    if (index >= 0) {
      accounts[index] = account;
    } else {
      accounts.add(account);
    }
  }

  @override
  Future<void> archiveAccount(String id) async {
    final index = accounts.indexWhere((item) => item.id == id);
    if (index >= 0) accounts[index] = accounts[index].copyWith(isArchived: true);
  }

  @override
  Future<List<AccountEventRecord>> listAccountEvents(String accountName) async => events.where((event) => event.accountName == accountName).toList();

  @override
  Future<List<TransactionRecord>> listAccountTransactions(String accountName) async => transactions.where((record) => record.accountName == accountName || record.fromAccountName == accountName || record.toAccountName == accountName).toList();

  @override
  Future<void> upsertAccountEvent(AccountEventRecord event) async {
    events.removeWhere((item) => item.id == event.id);
    events.add(event);
  }

  @override
  Future<void> deleteAccountEvent(String id) async {
    events.removeWhere((event) => event.id == id);
  }

  @override
  Future<List<CreditCardStatementEvent>> listCreditCardStatementEvents(String cardId) async => statementEvents.where((event) => event.cardId == cardId).toList();

  @override
  Future<void> upsertCreditCardStatementEvent(CreditCardStatementEvent event) async {
    statementEvents.removeWhere((item) => item.id == event.id);
    statementEvents.add(event);
  }

  @override
  Future<void> deleteCreditCardStatementEvent(String id) async {
    statementEvents.removeWhere((event) => event.id == id);
  }

  @override
  Future<List<CreditCardBankRuleProfile>> listCreditCardBankRuleProfiles() async => List.unmodifiable(bankRuleProfiles);

  @override
  Future<void> upsertCreditCardBankRuleProfile(CreditCardBankRuleProfile profile) async {
    bankRuleProfiles.removeWhere((item) => item.id == profile.id);
    bankRuleProfiles.add(profile);
  }

  @override
  Future<void> deleteCreditCardBankRuleProfile(String id) async {
    bankRuleProfiles.removeWhere((item) => item.id == id);
    bankRuleAssignments.updateAll((key, value) => value == id ? null : value);
  }

  @override
  Future<String?> getCreditCardBankRuleProfileId(String cardId) async => bankRuleAssignments[cardId];

  @override
  Future<void> setCreditCardBankRuleProfileId(String cardId, String? profileId) async {
    bankRuleAssignments[cardId] = profileId;
  }
}
