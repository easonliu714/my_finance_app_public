import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/features/account/account_event_record.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/account/debit_card_account_profile.dart';
import 'package:my_finance_app/features/account/debit_card_available_balance_read_source.dart';
import 'package:my_finance_app/features/transaction/debit_card_available_balance.dart';
import 'package:my_finance_app/features/transaction/debit_card_available_balance_read_service.dart';
import 'package:my_finance_app/features/transaction/debit_card_settlement.dart';
import 'package:my_finance_app/features/transaction/transaction_record.dart';
import 'package:my_finance_app/features/transaction/transaction_type.dart';

void main() {
  const bank = AccountRecord(
    id: 'bank-1',
    name: '薪轉銀行',
    type: AccountType.bank,
    initialBalance: 1000,
    sortOrder: 10,
  );
  const debitOne = AccountRecord(
    id: 'debit-1',
    name: '簽帳卡一',
    type: AccountType.debitCard,
    initialBalance: 0,
    sortOrder: 20,
  );
  const debitTwo = AccountRecord(
    id: 'debit-2',
    name: '簽帳卡二',
    type: AccountType.debitCard,
    initialBalance: 0,
    sortOrder: 30,
  );
  const cash = AccountRecord(
    id: 'cash-1',
    name: '現金',
    type: AccountType.cash,
    initialBalance: 0,
    sortOrder: 40,
  );

  final profile = DebitCardAccountProfile.link(
    debitCardAccountId: debitOne.id,
    linkedBankAccount: bank,
    debitCardCurrency: CurrencyCode.twd,
  );
  final initialEvent = AccountEventRecord(
    id: 'initial-bank-1',
    accountId: bank.id,
    accountName: bank.displayName,
    eventType: 'initial_balance',
    amount: 1000,
    currency: CurrencyCode.twd,
    exchangeRateToBase: 1,
    occurredAt: DateTime.utc(2000),
  );

  TransactionRecord transaction({
    required String id,
    required TransactionType type,
    required double amount,
    String accountName = '薪轉銀行',
    String? fromAccountName,
    String? toAccountName,
  }) {
    return TransactionRecord(
      id: id,
      type: type,
      amount: amount,
      category: type == TransactionType.income ? '薪資' : '日常',
      occurredAt: DateTime.utc(2026, 7, 1, 10),
      accountName: accountName,
      memberName: '自己',
      merchantName: '',
      tagName: '',
      note: '',
      fromAccountName: fromAccountName,
      toAccountName: toAccountName,
    );
  }

  DebitCardPendingSettlement pending({
    required String id,
    required String debitCardAccountId,
    required double amount,
  }) {
    return DebitCardPendingSettlement.authorize(
      id: id,
      debitCardAccountId: debitCardAccountId,
      linkedBankAccountId: bank.id,
      transactionId: 'transaction-$id',
      amount: amount,
      currency: CurrencyCode.twd,
      authorizedAt: DateTime.utc(2026, 7, 1, 12),
    );
  }

  test('loads repository inputs and returns shared-bank available balance', () async {
    final firstPending = pending(
      id: 'pending-1',
      debitCardAccountId: debitOne.id,
      amount: 300,
    );
    final secondPending = pending(
      id: 'pending-2',
      debitCardAccountId: debitTwo.id,
      amount: 200,
    );
    final terminal = pending(
      id: 'confirmed-1',
      debitCardAccountId: debitOne.id,
      amount: 100,
    ).confirm(DateTime.utc(2026, 7, 3, 12));
    final source = _FakeReadSource(
      accounts: const [bank, debitOne, debitTwo, cash],
      profiles: {debitOne.id: profile},
      events: [initialEvent],
      transactions: [
        transaction(
          id: 'income-1',
          type: TransactionType.income,
          amount: 300,
        ),
        transaction(
          id: 'expense-1',
          type: TransactionType.expense,
          amount: 50,
        ),
        transaction(
          id: 'transfer-1',
          type: TransactionType.transfer,
          amount: 100,
          fromAccountName: bank.displayName,
          toAccountName: cash.displayName,
        ),
      ],
      settlements: [firstPending, secondPending, terminal],
    );

    final snapshot = await DebitCardAvailableBalanceReadService(
      source: source,
    ).load(debitOne.id);

    expect(snapshot.ledgerBalance, 1150);
    expect(snapshot.reservedPendingAmount, 500);
    expect(snapshot.availableBalance, 650);
    expect(snapshot.activeReservationCount, 2);
    expect(snapshot.canAuthorize(650), isTrue);
    expect(snapshot.canAuthorize(651), isFalse);
    expect(source.requestedEventAccountNames, [bank.displayName]);
    expect(source.requestedTransactionAccountNames, [bank.displayName]);
    expect(source.pendingSettlementReadCount, 1);
  });

  test('stable event capability uses linked bank ID and rejects foreign rows', () async {
    final ownOldName = AccountEventRecord(
      id: 'owned-old-name', accountId: bank.id, accountName: '舊名稱',
      eventType: 'balance_correction', amount: -250, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    );
    final foreign = AccountEventRecord(
      id: 'foreign-claimed-label', accountId: cash.id, accountName: bank.displayName,
      eventType: 'balance_correction', amount: 900, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    );
    final source = _StableReadSource(
      accounts: const [bank, debitOne, cash],
      profiles: {debitOne.id: profile},
      events: [initialEvent, ownOldName, foreign],
      transactions: [transaction(id: 'ordinary', type: TransactionType.expense, amount: 100)],
      settlements: [pending(id: 'pending', debitCardAccountId: debitOne.id, amount: 50)],
    );
    final snapshot = await DebitCardAvailableBalanceReadService(source: source)
        .load(debitOne.id);
    expect(snapshot.ledgerBalance, 650);
    expect(snapshot.reservedPendingAmount, 50);
    expect(snapshot.availableBalance, 600);
    expect(source.requestedEventAccountIds, [bank.id]);
    expect(source.requestedEventAccountNames, isEmpty);
    expect(source.requestedTransactionAccountNames, [bank.displayName]);
  });

  test('legacy label source excludes foreign same-label events without changing transaction contract', () async {
    final foreign = AccountEventRecord(
      id: 'foreign', accountId: cash.id, accountName: bank.displayName,
      eventType: 'balance_correction', amount: -900, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    );
    final source = _FakeReadSource(
      accounts: const [bank, debitOne, cash],
      profiles: {debitOne.id: profile},
      events: [initialEvent, foreign],
      transactions: [transaction(id: 'ordinary', type: TransactionType.expense, amount: 100)],
      settlements: const [],
    );
    final snapshot = await DebitCardAvailableBalanceReadService(source: source)
        .load(debitOne.id);
    expect(snapshot.ledgerBalance, 900);
    expect(snapshot.availableBalance, 900);
    expect(source.requestedEventAccountNames, [bank.displayName]);
    expect(source.requestedTransactionAccountNames, [bank.displayName]);
  });

  test('failed stable event read does not fall back to legacy display label', () async {
    final source = _StableReadSource(
      accounts: const [bank, debitOne],
      profiles: {debitOne.id: profile},
      events: [initialEvent],
      transactions: const [],
      settlements: const [],
      failStableRead: true,
    );
    await expectLater(
      DebitCardAvailableBalanceReadService(source: source).load(debitOne.id),
      throwsA(isA<StateError>()),
    );
    expect(source.requestedEventAccountIds, [bank.id]);
    expect(source.requestedEventAccountNames, isEmpty);
    expect(source.requestedTransactionAccountNames, isEmpty);
    expect(source.pendingSettlementReadCount, 0);
  });


  for (final scenario in [
    (targetBank: true, archived: false, stable: true),
    (targetBank: false, archived: true, stable: true),
    (targetBank: true, archived: true, stable: false),
    (targetBank: false, archived: false, stable: false),
  ]) {
    test('selected display-label collision fails before downstream reads: bank=${scenario.targetBank}, archived=${scenario.archived}, stable=${scenario.stable}', () async {
      final selected = (scenario.targetBank ? bank : debitOne).copyWith(suffix: '1234');
      final currentBank = scenario.targetBank ? selected : bank;
      final currentDebit = scenario.targetBank ? debitOne : selected;
      final collision = AccountRecord(
        id: 'collision', name: selected.displayName, type: AccountType.cash,
        initialBalance: 0, sortOrder: 99, isArchived: scenario.archived,
      );
      final accounts = [currentBank, currentDebit, collision];
      final profiles = {
        currentDebit.id: DebitCardAccountProfile.link(
          debitCardAccountId: currentDebit.id,
          linkedBankAccount: currentBank,
          debitCardCurrency: CurrencyCode.twd,
        ),
      };
      final _FakeReadSource source = scenario.stable
          ? _StableReadSource(
              accounts: accounts, profiles: profiles, events: [initialEvent],
              transactions: const [], settlements: const [],
            )
          : _FakeReadSource(
              accounts: accounts, profiles: profiles, events: [initialEvent],
              transactions: const [], settlements: const [],
            );
      await expectLater(
        DebitCardAvailableBalanceReadService(source: source).load(currentDebit.id),
        throwsA(isA<DebitCardAvailableBalanceReadException>().having(
          (e) => e.code, 'code',
          DebitCardAvailableBalanceReadErrorCode.ambiguousAccountLabel,
        )),
      );
      expect(source.requestedEventAccountNames, isEmpty);
      expect(source.requestedTransactionAccountNames, isEmpty);
      expect(source.pendingSettlementReadCount, 0);
      if (source is _StableReadSource) {
        expect(source.requestedEventAccountIds, isEmpty);
      }
    });
  }

  test('unrelated archived label collision is not a false hold for selected unique bank and card', () async {
    const unrelatedA = AccountRecord(id: 'other-a', name: 'Other', type: AccountType.cash,
      initialBalance: 0, sortOrder: 70, suffix: '1234');
    final unrelatedB = AccountRecord(
      id: 'other-b', name: unrelatedA.displayName, type: AccountType.cash,
      initialBalance: 0, sortOrder: 80, isArchived: true,
    );
    final source = _StableReadSource(
      accounts: [bank, debitOne, unrelatedA, unrelatedB],
      profiles: {debitOne.id: profile}, events: [initialEvent],
      transactions: const [], settlements: const [],
    );
    final snapshot = await DebitCardAvailableBalanceReadService(source: source)
      .load(debitOne.id);
    expect(snapshot.ledgerBalance, 1000);
    expect(snapshot.availableBalance, 1000);
    expect(source.requestedEventAccountIds, [bank.id]);
    expect(source.requestedTransactionAccountNames, [bank.displayName]);
  });

  test('snapshot capability keeps all financial reads inside the supplied stable source', () async {
    final inner = _StableReadSource(
      accounts: const [bank, debitOne],
      profiles: {debitOne.id: profile},
      events: [initialEvent],
      transactions: [transaction(id: 'expense', type: TransactionType.expense, amount: 100)],
      settlements: [pending(id: 'pending', debitCardAccountId: debitOne.id, amount: 200)],
    );
    final source = _SnapshotReadSource(inner);
    final snapshot = await DebitCardAvailableBalanceReadService(source: source)
      .load(debitOne.id);
    expect(snapshot.ledgerBalance, 900);
    expect(snapshot.reservedPendingAmount, 200);
    expect(snapshot.availableBalance, 700);
    expect(source.snapshotCalls, 1);
    expect(source.outerReads, 0);
    expect(inner.requestedEventAccountIds, [bank.id]);
    expect(inner.requestedEventAccountNames, isEmpty);
    expect(inner.requestedTransactionAccountNames, [bank.displayName]);
    expect(inner.pendingSettlementReadCount, 1);
  });

  test('snapshot capability failure propagates without outer read fallback', () async {
    final inner = _StableReadSource(
      accounts: const [bank, debitOne], profiles: {debitOne.id: profile},
      events: [initialEvent], transactions: const [], settlements: const [],
    );
    final source = _SnapshotReadSource(inner, failBeforeRead: true);
    await expectLater(
      DebitCardAvailableBalanceReadService(source: source).load(debitOne.id),
      throwsA(isA<StateError>().having((e) => e.message, 'message', 'snapshot unavailable')),
    );
    expect(source.snapshotCalls, 1);
    expect(source.outerReads, 0);
    expect(inner.requestedEventAccountIds, isEmpty);
    expect(inner.requestedTransactionAccountNames, isEmpty);
    expect(inner.pendingSettlementReadCount, 0);
  });

  test('snapshot callback stable failure propagates without retrying outside snapshot', () async {
    final inner = _StableReadSource(
      accounts: const [bank, debitOne], profiles: {debitOne.id: profile},
      events: [initialEvent], transactions: const [], settlements: const [],
      failStableRead: true,
    );
    final source = _SnapshotReadSource(inner);
    await expectLater(
      DebitCardAvailableBalanceReadService(source: source).load(debitOne.id),
      throwsA(isA<StateError>().having((e) => e.message, 'message', 'fixture stable read failed')),
    );
    expect(source.snapshotCalls, 1);
    expect(source.outerReads, 0);
    expect(inner.requestedEventAccountIds, [bank.id]);
    expect(inner.requestedTransactionAccountNames, isEmpty);
    expect(inner.pendingSettlementReadCount, 0);
  });

  test('missing debit-card account fails closed', () async {
    final source = _FakeReadSource(
      accounts: const [bank],
      profiles: const {},
      events: const [],
      transactions: const [],
      settlements: const [],
    );

    await expectLater(
      DebitCardAvailableBalanceReadService(source: source).load('missing'),
      throwsA(
        isA<DebitCardAvailableBalanceReadException>().having(
          (error) => error.code,
          'code',
          DebitCardAvailableBalanceReadErrorCode.debitCardAccountNotFound,
        ),
      ),
    );
  });

  test('missing profile fails closed', () async {
    final source = _FakeReadSource(
      accounts: const [bank, debitOne],
      profiles: const {},
      events: const [],
      transactions: const [],
      settlements: const [],
    );

    await expectLater(
      DebitCardAvailableBalanceReadService(source: source).load(debitOne.id),
      throwsA(
        isA<DebitCardAvailableBalanceReadException>().having(
          (error) => error.code,
          'code',
          DebitCardAvailableBalanceReadErrorCode.profileNotFound,
        ),
      ),
    );
  });

  test('missing linked bank account fails closed', () async {
    final source = _FakeReadSource(
      accounts: const [debitOne],
      profiles: {debitOne.id: profile},
      events: const [],
      transactions: const [],
      settlements: const [],
    );

    await expectLater(
      DebitCardAvailableBalanceReadService(source: source).load(debitOne.id),
      throwsA(
        isA<DebitCardAvailableBalanceReadException>().having(
          (error) => error.code,
          'code',
          DebitCardAvailableBalanceReadErrorCode.linkedBankAccountNotFound,
        ),
      ),
    );
  });

  test('archived linked bank validation remains fail closed', () async {
    final source = _FakeReadSource(
      accounts: [bank.copyWith(isArchived: true), debitOne],
      profiles: {debitOne.id: profile},
      events: [initialEvent],
      transactions: const [],
      settlements: const [],
    );

    await expectLater(
      DebitCardAvailableBalanceReadService(source: source).load(debitOne.id),
      throwsA(
        isA<DebitCardAvailableBalanceContextException>().having(
          (error) => error.code,
          'code',
          DebitCardAvailableBalanceContextErrorCode.linkedBankAccountArchived,
        ),
      ),
    );
  });
}

class _FakeReadSource implements DebitCardAvailableBalanceReadSource {
  _FakeReadSource({
    required this.accounts,
    required this.profiles,
    required this.events,
    required this.transactions,
    required this.settlements,
  });

  final List<AccountRecord> accounts;
  final Map<String, DebitCardAccountProfile> profiles;
  final List<AccountEventRecord> events;
  final List<TransactionRecord> transactions;
  final List<DebitCardPendingSettlement> settlements;

  final List<String> requestedEventAccountNames = [];
  final List<String> requestedTransactionAccountNames = [];
  int pendingSettlementReadCount = 0;

  @override
  Future<DebitCardAccountProfile?> getDebitCardProfile(String accountId) async {
    return profiles[accountId];
  }

  @override
  Future<List<AccountRecord>> listAccounts({
    bool includeArchived = false,
  }) async {
    if (includeArchived) return List.of(accounts);
    return accounts.where((account) => !account.isArchived).toList();
  }

  @override
  Future<List<AccountEventRecord>> listAccountEvents(
    String accountName,
  ) async {
    requestedEventAccountNames.add(accountName);
    return events.where((event) => event.accountName == accountName).toList();
  }

  @override
  Future<List<TransactionRecord>> listAccountTransactions(
    String accountName,
  ) async {
    requestedTransactionAccountNames.add(accountName);
    return transactions.where((transaction) {
      return transaction.accountName == accountName ||
          transaction.fromAccountName == accountName ||
          transaction.toAccountName == accountName;
    }).toList();
  }

  @override
  Future<List<DebitCardPendingSettlement>>
      listPendingDebitCardSettlements() async {
    pendingSettlementReadCount += 1;
    return List.of(settlements);
  }
}


class _StableReadSource extends _FakeReadSource
    implements StableDebitCardAccountEventReadSource {
  _StableReadSource({
    required super.accounts,
    required super.profiles,
    required super.events,
    required super.transactions,
    required super.settlements,
    this.failStableRead = false,
  });

  final bool failStableRead;
  final List<String> requestedEventAccountIds = [];

  @override
  Future<List<AccountEventRecord>> listAccountEventsById(String accountId) async {
    requestedEventAccountIds.add(accountId);
    if (failStableRead) throw StateError('fixture stable read failed');
    // Deliberately return mixed-owner rows: service must verify the contract.
    return List.of(events);
  }
}

class _SnapshotReadSource extends _FakeReadSource
    implements DebitCardSnapshotReadSource {
  _SnapshotReadSource(this.inner, {this.failBeforeRead = false})
      : super(accounts: const [], profiles: const {}, events: const [],
          transactions: const [], settlements: const []);

  final _StableReadSource inner;
  final bool failBeforeRead;
  int snapshotCalls = 0;
  int outerReads = 0;

  @override
  Future<List<AccountRecord>> listAccounts({bool includeArchived = false}) async {
    outerReads += 1;
    throw StateError('outer source must not read');
  }

  @override
  Future<T> withDebitCardSnapshot<T>(
    Future<T> Function(DebitCardAvailableBalanceReadSource) read,
  ) async {
    snapshotCalls += 1;
    if (failBeforeRead) throw StateError('snapshot unavailable');
    return read(inner);
  }
}
