import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/database/production_schema_v21.dart';
import 'package:my_finance_app/features/account/account_event_record.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/account/stored_value_auto_top_up_service.dart';
import 'package:my_finance_app/features/account/wallet_top_up_execution.dart';
import 'package:my_finance_app/features/account/wallet_top_up_persistence.dart';
import 'package:my_finance_app/features/account/wallet_top_up_recommendation.dart';
import 'package:my_finance_app/features/account/wallet_top_up_repository.dart';
import 'package:my_finance_app/features/transaction/auto_top_up_transaction_store.dart';
import 'package:my_finance_app/features/transaction/transaction_record.dart';
import 'package:my_finance_app/features/transaction/transaction_providers.dart';
import 'package:my_finance_app/features/transaction/transaction_store.dart';
import 'package:my_finance_app/features/transaction/transaction_repository.dart';
import 'package:my_finance_app/features/transaction/transaction_ledger_refresh_signal.dart';
import 'package:my_finance_app/features/transaction/transaction_type.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('exact seeded identity lookup finds rows outside recent 5000',
      () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    final repository = TransactionRepository.forTesting(db);
    final TransactionStore store =
        AutoTopUpTransactionStore.forTesting(repository);
    final old = _expense(id: 'voice-old-fixture', amount: 72).copyWith(
      occurredAt: DateTime.utc(2020, 1, 1),
    );
    await db.insert('transactions', old.toMap());
    final batch = db.batch();
    for (var i = 0; i < 5000; i++) {
      batch.insert('transactions', _expense(id: 'new-$i', amount: 1).toMap());
    }
    await batch.commit(noResult: true);
    expect((await store.listRecent(limit: 5000)).any((r) => r.id == old.id),
        isFalse);
    expect(await store.existsById(old.id), isTrue);
    expect(await store.existsById('  ${old.id}  '), isTrue);
    expect(await store.existsById('missing-fixture'), isFalse);
    expect(await store.existsById('  '), isFalse);
    expect(await repository.containsTransactionId(old.id), isTrue);
    expect(await _count(db, 'transactions'), 5001);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
    expect((await db.query('transactions', where: 'id = ?',
        whereArgs: [old.id])).single['amount'], 72);
  });

  for (final archived in [false, true]) {
    test('repository ordinary insert and update reject ambiguous label archived=$archived',
        () async {
      final db = await _openDatabase();
      addTearDown(db.close);
      final repository = TransactionRepository.forTesting(db);
      final original = _expense(id: 'ordinary-original', amount: 50);
      await repository.insert(original);
      final composed = _wallet.copyWith(suffix: '1234');
      await db.update('accounts', composed.toMap(),
          where: 'id = ?', whereArgs: [_wallet.id]);
      await db.insert('accounts', AccountRecord(
        id: 'ordinary-collision',
        name: composed.displayName,
        type: AccountType.cash,
        initialBalance: 0,
        sortOrder: 99,
        isArchived: archived,
      ).toMap());
      final before = await db.query('transactions');
      final eventsBefore = await db.query('account_events');
      final error = throwsA(isA<StateError>().having(
        (e) => e.message, 'message', contains('帳戶名稱識別不唯一'),
      ));
      await expectLater(repository.insert(
        original.copyWith(id: 'ordinary-new', accountName: composed.displayName),
      ), error);
      await expectLater(repository.update(
        original.copyWith(accountName: composed.displayName, amount: 99),
      ), error);
      await expectLater(repository.insert(
        original.copyWith(
          id: 'ordinary-transfer',
          type: TransactionType.transfer,
          accountName: _funding.displayName,
          fromAccountName: _funding.displayName,
          toAccountName: composed.displayName,
        ),
      ), error);
      expect(await db.query('transactions'), before);
      expect(await db.query('account_events'), eventsBefore);
      expect(await _count(db, 'wallet_top_up_executions'), 0);
    });
  }

  test('repository unique and legacy unmatched labels preserve ordinary writes',
      () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    final repository = TransactionRepository.forTesting(db);
    final unique = _expense(id: 'ordinary-unique', amount: 50);
    await repository.insert(unique);
    await repository.update(unique.copyWith(amount: 75));
    final legacy = unique.copyWith(
      id: 'ordinary-legacy', accountName: 'legacy unmatched',
    );
    await repository.insert(legacy);
    await repository.update(legacy.copyWith(amount: 25));
    final rows = await db.query('transactions', orderBy: 'id');
    expect(rows, hasLength(2));
    expect(rows[0]['account_name'], 'legacy unmatched');
    expect(rows[0]['amount'], 25);
    expect(rows[1]['account_name'], _wallet.displayName);
    expect(rows[1]['amount'], 75);
  });

  test('repository invoice award update keeps consent invalidation', () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    final repository = TransactionRepository.forTesting(db);
    final source = _expense(id: 'invoice-award-income:fixture', amount: 50);
    await repository.insert(source);
    final signal = TransactionLedgerRefreshSignal.instance;
    final generation = signal.consentGeneration;
    await repository.update(source.copyWith(amount: 75));
    expect(signal.isConsentCurrent(generation), isFalse);
    expect((await db.query('transactions')).single['amount'], 75);
  });

  test('stale non-debit route rejects new debit expense without writes',
      () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    final source = _expense(id: 'stale-nondebit', amount: 50);
    await db.update('accounts', _wallet.copyWith(type: AccountType.debitCard).toMap(),
        where: 'id = ?', whereArgs: [_wallet.id]);
    final events = await db.query('account_events');
    await expectLater(StoredValueAutoTopUpService(db).insertSourceTransaction(source),
        throwsA(isA<StateError>().having(
          (e) => e.message, 'message', contains('簽帳金融卡帳戶識別已變更'),
        )));
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
    expect(await db.query('account_events'), events);
  });

  test('stale debit route cannot fall back to an ordinary insert', () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    final repository = TransactionRepository.forTesting(db);
    final source = _expense(id: 'stale-debit', amount: 50);
    final events = await db.query('account_events');
    await expectLater(repository.insertDebitCardExpense(
        source, expectedAccountId: _wallet.id),
        throwsA(isA<StateError>().having(
          (e) => e.message, 'message', contains('簽帳金融卡帳戶識別已變更'),
        )));
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
    expect(await db.query('account_events'), events);
  });

  test('stale debit route cannot silently substitute another account id',
      () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    await db.update('accounts', _wallet.copyWith(type: AccountType.debitCard).toMap(),
        where: 'id = ?', whereArgs: [_wallet.id]);
    final repository = TransactionRepository.forTesting(db);
    await expectLater(repository.insertDebitCardExpense(
        _expense(id: 'stale-debit-id', amount: 50),
        expectedAccountId: 'different-prior-id'),
        throwsA(isA<StateError>().having(
          (e) => e.message, 'message', contains('簽帳金融卡帳戶識別已變更'),
        )));
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
  });

  test('existing non-debit source replay stays non-writing after type change',
      () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    final service = StoredValueAutoTopUpService(db);
    final source = _expense(id: 'stale-route-replay', amount: 50);
    final first = await service.insertSourceTransaction(source);
    expect(first.sourceInserted, isTrue);
    await db.update('accounts', _wallet.copyWith(type: AccountType.debitCard).toMap(),
        where: 'id = ?', whereArgs: [_wallet.id]);
    final rows = await db.query('transactions');
    final replay = await service.insertSourceTransaction(source);
    expect(replay.replayed, isTrue);
    expect(replay.sourceInserted, isFalse);
    expect(await db.query('transactions'), rows);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
  });

  for (final scenario in ['replacement', 'archived', 'renamed', 'debit-replacement']) {
    test('reviewed writer rejects $scenario before any financial row', () async {
      final db = await _openDatabase();
      addTearDown(db.close);
      final source = _expense(id: 'reviewed-$scenario', amount: 50);
      final changed = switch (scenario) {
        'replacement' => _wallet.copyWith(id: 'different-id'),
        'archived' => _wallet.copyWith(isArchived: true),
        'renamed' => _wallet.copyWith(name: 'renamed-wallet'),
        _ => _wallet.copyWith(id: 'different-id', type: AccountType.debitCard),
      };
      await db.update('accounts', changed.toMap(),
          where: 'id = ?', whereArgs: [_wallet.id]);
      final events = await db.query('account_events');
      await expectLater(
        AutoTopUpTransactionStore.forTesting(TransactionRepository.forTesting(db)).insertReviewedExpense(
          source, expectedAccountId: _wallet.id,
        ),
        throwsA(isA<StateError>().having(
          (e) => e.message, 'message', contains('草稿付款帳戶身分已變更'),
        )),
      );
      expect(await _count(db, 'transactions'), 0);
      expect(await _count(db, 'wallet_top_up_executions'), 0);
      expect(await db.query('account_events'), events);
    });
  }

  test('reviewed writer preserves valid wallet identity and existing rule atomicity',
      () async {
    final db = await _openDatabase(walletBalance: 149, fundingBalance: 1000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final source = _expense(id: 'reviewed-valid', amount: 50);
    await AutoTopUpTransactionStore.forTesting(TransactionRepository.forTesting(db)).insertReviewedExpense(
      source, expectedAccountId: _wallet.id,
    );
    final rows = await db.query('transactions');
    expect(rows, hasLength(2));
    expect(rows.where((row) => row['id'] == source.id).single['account_name'],
        _wallet.displayName);
    expect(await _count(db, 'wallet_top_up_executions'), 1);
  });

  test('reviewed replay reports no new write and preserves rule ledger',
      () async {
    final db = await _openDatabase(walletBalance: 149, fundingBalance: 1000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final store = AutoTopUpTransactionStore.forTesting(
        TransactionRepository.forTesting(db));
    final source = _expense(id: 'reviewed-race', amount: 50);
    await store.insertReviewedExpense(source, expectedAccountId: _wallet.id);
    final rows = await db.query('transactions');
    final executions = await db.query('wallet_top_up_executions');
    final events = await db.query('account_events');
    expect(rows, hasLength(2));
    expect(executions, hasLength(1));
    for (final replay in [source, source.copyWith(amount: 51)]) {
      await expectLater(
        store.insertReviewedExpense(replay, expectedAccountId: _wallet.id),
        throwsA(isA<ReviewedDraftAlreadyRecorded>()),
      );
    }
    expect(await db.query('transactions'), rows);
    expect(await db.query('wallet_top_up_executions'), executions);
    expect(await db.query('account_events'), events);
  });

  test('fresh Schema V21 creates immutable execution ledger', () async {
    final db = await _openDatabase();
    addTearDown(db.close);

    expect(canonicalProductionSchemaVersion, 21);
    final names = await _schemaObjects(db);
    expect(
      names,
      containsAll(<String>{
        'wallet_top_up_executions',
        'trg_wallet_top_up_executions_no_update',
        'trg_wallet_top_up_executions_no_delete',
      }),
    );
  });

  test('balance 99 below 100 atomically posts fixed 500 transfer', () async {
    final db = await _openDatabase(walletBalance: 600, fundingBalance: 2000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final service = StoredValueAutoTopUpService(
      db,
      clock: () => DateTime.utc(2026, 7, 4, 13),
    );

    final result = await service.insertSourceTransaction(
      _expense(id: 'expense-99', amount: 501),
    );

    expect(result.sourceInserted, isTrue);
    expect(result.replayed, isFalse);
    expect(result.posted, isTrue);
    expect(result.execution?.balanceAfterExpense, 99);
    expect(result.execution?.threshold, 100);
    expect(result.execution?.topUpAmount, 500);
    expect(result.execution?.fundingAccountId, _funding.id);

    final transactions = await db.query(
      'transactions',
      orderBy: 'occurred_at ASC',
    );
    expect(transactions, hasLength(2));
    final transfer = TransactionRecord.fromMap(transactions.last);
    expect(transfer.type, TransactionType.transfer);
    expect(transfer.amount, 500);
    expect(transfer.fromAccountName, _funding.displayName);
    expect(transfer.toAccountName, _wallet.displayName);
    expect(transfer.tagName, '低餘額規則');
  });

  test('balance exactly 100 records not-needed and creates no transfer',
      () async {
    final db = await _openDatabase(walletBalance: 600, fundingBalance: 2000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final service = StoredValueAutoTopUpService(
      db,
      clock: () => DateTime.utc(2026, 7, 4, 13),
    );

    final result = await service.insertSourceTransaction(
      _expense(id: 'expense-100', amount: 500),
    );

    expect(result.posted, isFalse);
    expect(
      result.execution?.outcome,
      WalletTopUpExecutionOutcome.notNeeded,
    );
    expect(result.execution?.balanceAfterExpense, 100);
    expect(await _count(db, 'transactions'), 1);
  });

  test('source replay is idempotent and does not duplicate transfer', () async {
    final db = await _openDatabase(walletBalance: 600, fundingBalance: 2000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final service = StoredValueAutoTopUpService(
      db,
      clock: () => DateTime.utc(2026, 7, 4, 13),
    );
    final source = _expense(id: 'expense-replay', amount: 501);

    final first = await service.insertSourceTransaction(source);
    final replay = await service.insertSourceTransaction(source);

    expect(first.posted, isTrue);
    expect(replay.replayed, isTrue);
    expect(replay.execution?.id, first.execution?.id);
    expect(await _count(db, 'transactions'), 2);
    expect(await _count(db, 'wallet_top_up_executions'), 1);
  });

  test('insufficient linked funding fails closed without partial transfer',
      () async {
    final db = await _openDatabase(walletBalance: 600, fundingBalance: 300);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final service = StoredValueAutoTopUpService(
      db,
      clock: () => DateTime.utc(2026, 7, 4, 13),
    );

    final result = await service.insertSourceTransaction(
      _expense(id: 'expense-insufficient', amount: 501),
    );

    expect(result.posted, isFalse);
    expect(
      result.execution?.outcome,
      WalletTopUpExecutionOutcome.fundingInsufficient,
    );
    expect(result.execution?.topUpAmount, 500);
    expect(result.execution?.fundingBalanceBeforeTopUp, 300);
    expect(await _count(db, 'transactions'), 1);
  });

  for (final archived in [false, true]) {
    test('ambiguous source label archived=$archived rejects every new row',
        () async {
      final db = await _openDatabase(walletBalance: 600, fundingBalance: 2000);
      addTearDown(db.close);
      await _saveFixedProfile(db);
      final composed = _wallet.copyWith(suffix: '1234');
      await db.update('accounts', composed.toMap(),
          where: 'id = ?', whereArgs: [_wallet.id]);
      await db.insert('accounts', AccountRecord(
        id: 'collision',
        name: composed.displayName,
        type: AccountType.cash,
        initialBalance: 0,
        sortOrder: 99,
        isArchived: archived,
      ).toMap());
      final before = await db.query('account_events');
      await expectLater(
        StoredValueAutoTopUpService(db).insertSourceTransaction(
          _expense(id: 'ambiguous-source', amount: 501)
              .copyWith(accountName: composed.displayName),
        ),
        throwsA(isA<StateError>().having(
          (e) => e.message, 'message', contains('帳戶名稱識別不唯一'),
        )),
      );
      expect(await _count(db, 'transactions'), 0);
      expect(await _count(db, 'wallet_top_up_executions'), 0);
      expect(await db.query('account_events'), before);
    });
  }

  test('ambiguous funding label rolls back source and automatic transfer',
      () async {
    final db = await _openDatabase(walletBalance: 600, fundingBalance: 2000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final composed = _funding.copyWith(suffix: '1234');
    await db.update('accounts', composed.toMap(),
        where: 'id = ?', whereArgs: [_funding.id]);
    await db.insert('accounts', AccountRecord(
      id: 'collision',
      name: composed.displayName,
      type: AccountType.cash,
      initialBalance: 0,
      sortOrder: 99,
      isArchived: true,
    ).toMap());
    final before = await db.query('account_events');
    await expectLater(
      StoredValueAutoTopUpService(db).insertSourceTransaction(
        _expense(id: 'ambiguous-funding', amount: 501),
      ),
      throwsA(isA<StateError>().having(
        (e) => e.message, 'message', contains('帳戶名稱識別不唯一'),
      )),
    );
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
    expect(await db.query('account_events'), before);
  });

  test('ambiguous transfer destination rejects non-expense source',
      () async {
    final db = await _openDatabase();
    addTearDown(db.close);
    final composed = _wallet.copyWith(suffix: '1234');
    await db.update('accounts', composed.toMap(),
        where: 'id = ?', whereArgs: [_wallet.id]);
    await db.insert('accounts', AccountRecord(
      id: 'collision',
      name: composed.displayName,
      type: AccountType.cash,
      initialBalance: 0,
      sortOrder: 99,
    ).toMap());
    await expectLater(
      StoredValueAutoTopUpService(db).insertSourceTransaction(
        _expense(id: 'ambiguous-transfer', amount: 50).copyWith(
          type: TransactionType.transfer,
          accountName: _funding.displayName,
          fromAccountName: _funding.displayName,
          toAccountName: composed.displayName,
        ),
      ),
      throwsA(isA<StateError>().having(
        (e) => e.message, 'message', contains('帳戶名稱識別不唯一'),
      )),
    );
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
  });

  test('execution ledger is append-only', () async {
    final db = await _openDatabase(walletBalance: 600, fundingBalance: 2000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    final service = StoredValueAutoTopUpService(
      db,
      clock: () => DateTime.utc(2026, 7, 4, 13),
    );
    final result = await service.insertSourceTransaction(
      _expense(id: 'expense-immutable', amount: 501),
    );

    await expectLater(
      db.update(
        'wallet_top_up_executions',
        <String, Object?>{'reason_code': 'changed'},
        where: 'id = ?',
        whereArgs: <Object?>[result.execution!.id],
      ),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      db.delete(
        'wallet_top_up_executions',
        where: 'id = ?',
        whereArgs: <Object?>[result.execution!.id],
      ),
      throwsA(isA<DatabaseException>()),
    );
  });

  test('execution insert failure rolls back source and generated transfer',
      () async {
    final db = await _openDatabase(walletBalance: 600, fundingBalance: 2000);
    addTearDown(db.close);
    await _saveFixedProfile(db);
    await db.execute('''
      CREATE TRIGGER fail_wallet_top_up_execution
      BEFORE INSERT ON wallet_top_up_executions
      BEGIN
        SELECT RAISE(ABORT, 'injected execution failure');
      END
    ''');
    final service = StoredValueAutoTopUpService(
      db,
      clock: () => DateTime.utc(2026, 7, 4, 13),
    );

    await expectLater(
      service.insertSourceTransaction(
        _expense(id: 'expense-rollback', amount: 501),
      ),
      throwsA(isA<DatabaseException>()),
    );

    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'wallet_top_up_executions'), 0);
  });
}

const _wallet = AccountRecord(
  id: 'stored-value-1',
  name: '交通儲值卡',
  type: AccountType.storedValue,
  initialBalance: 0,
  sortOrder: 10,
);

const _funding = AccountRecord(
  id: 'bank-1',
  name: '連結銀行帳戶',
  type: AccountType.bank,
  initialBalance: 0,
  sortOrder: 20,
);

Future<Database> _openDatabase({
  double walletBalance = 0,
  double fundingBalance = 0,
}) async {
  final db = await openDatabase(
    inMemoryDatabasePath,
    singleInstance: false,
    onConfigure: (database) => database.execute('PRAGMA foreign_keys = ON'),
  );
  await _createCoreTables(db);
  await createCanonicalProductionV21Tables(db);
  await db.insert('accounts', _wallet.toMap());
  await db.insert('accounts', _funding.toMap());
  await db.insert(
    'account_events',
    _initialEvent(_wallet, walletBalance).toMap(),
  );
  await db.insert(
    'account_events',
    _initialEvent(_funding, fundingBalance).toMap(),
  );
  return db;
}

Future<void> _saveFixedProfile(Database db) async {
  final now = DateTime.utc(2026, 7, 4, 12);
  await WalletTopUpRepository(db).upsertProfile(
    StoredWalletTopUpProfile(
      id: 'profile-fixed-500',
      targetAccountId: _wallet.id,
      fundingAccountId: _funding.id,
      currency: CurrencyCode.twd,
      threshold: 100,
      amountMode: WalletTopUpAmountMode.fixedAmount,
      targetBalance: 0,
      fixedAmount: 500,
      cooldown: Duration.zero,
      isEnabled: true,
      createdAt: now,
      updatedAt: now,
    ),
    now: now,
  );
}

AccountEventRecord _initialEvent(AccountRecord account, double amount) {
  return AccountEventRecord(
    id: '${account.id}-initial',
    accountId: account.id,
    accountName: account.displayName,
    eventType: 'initial_balance',
    amount: amount,
    currency: account.currency,
    exchangeRateToBase: account.currency.defaultRateToTwd,
    occurredAt: DateTime.utc(2026, 1, 1),
    note: 'test opening balance',
  );
}

TransactionRecord _expense({required String id, required double amount}) {
  return TransactionRecord(
    id: id,
    type: TransactionType.expense,
    amount: amount,
    category: '交通',
    occurredAt: DateTime.utc(2026, 7, 4, 12, 30),
    accountName: _wallet.displayName,
    memberName: '自己',
    merchantName: '交通扣款',
    tagName: '消費',
    note: '',
  );
}

Future<void> _createCoreTables(Database db) async {
  await db.execute('''
    CREATE TABLE accounts (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      type TEXT NOT NULL,
      initial_balance REAL NOT NULL DEFAULT 0,
      sort_order INTEGER NOT NULL DEFAULT 0,
      suffix TEXT NOT NULL DEFAULT '',
      currency_code TEXT NOT NULL DEFAULT 'TWD',
      credit_limit REAL NOT NULL DEFAULT 0,
      statement_day INTEGER NOT NULL DEFAULT 1,
      payment_due_day INTEGER NOT NULL DEFAULT 1,
      payment_reminder_enabled INTEGER NOT NULL DEFAULT 0,
      reminder_days_before INTEGER NOT NULL DEFAULT 3,
      loan_principal REAL NOT NULL DEFAULT 0,
      annual_interest_rate REAL NOT NULL DEFAULT 0,
      loan_term_months INTEGER NOT NULL DEFAULT 0,
      loan_repayment_method TEXT NOT NULL DEFAULT 'equalPrincipalAndInterest',
      loan_payment_due_day INTEGER NOT NULL DEFAULT 1,
      loan_reminder_enabled INTEGER NOT NULL DEFAULT 0,
      loan_reminder_days_before INTEGER NOT NULL DEFAULT 3,
      loan_start_date TEXT,
      loan_disbursement_account_name TEXT NOT NULL DEFAULT '',
      loan_handling_fee REAL NOT NULL DEFAULT 0,
      loan_disbursement_created INTEGER NOT NULL DEFAULT 0,
      note TEXT NOT NULL DEFAULT '',
      is_archived INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
      updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  ''');
  await db.execute('''
    CREATE TABLE transactions (
      id TEXT PRIMARY KEY,
      type TEXT NOT NULL,
      amount REAL NOT NULL,
      category TEXT NOT NULL,
      occurred_at TEXT NOT NULL,
      account_name TEXT NOT NULL,
      member_name TEXT NOT NULL,
      merchant_name TEXT NOT NULL,
      tag_name TEXT NOT NULL,
      note TEXT NOT NULL,
      currency_code TEXT NOT NULL DEFAULT 'TWD',
      exchange_rate_to_base REAL NOT NULL DEFAULT 1,
      base_amount REAL NOT NULL DEFAULT 0,
      from_account_name TEXT,
      to_account_name TEXT,
      repayment_group_id TEXT,
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  ''');
  await db.execute('''
    CREATE TABLE account_events (
      id TEXT PRIMARY KEY,
      account_id TEXT NOT NULL,
      account_name TEXT NOT NULL,
      event_type TEXT NOT NULL,
      amount REAL NOT NULL,
      currency_code TEXT NOT NULL,
      exchange_rate_to_base REAL NOT NULL DEFAULT 1,
      base_amount REAL NOT NULL DEFAULT 0,
      occurred_at TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT ''
    )
  ''');
}

Future<Set<String>> _schemaObjects(Database db) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'",
  );
  return rows.map((row) => row['name']).whereType<String>().toSet();
}

Future<int> _count(Database db, String tableName) async {
  final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM $tableName');
  return (rows.single['c'] as num).toInt();
}
