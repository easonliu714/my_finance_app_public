import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/database/production_schema_v18.dart';
import 'package:my_finance_app/database/production_schema_v19.dart' show createCanonicalProductionV19Tables;
import 'package:my_finance_app/features/account/account_event_record.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/account/account_repository.dart';
import 'package:my_finance_app/features/account/debit_card_account_profile.dart';
import 'package:my_finance_app/features/account/debit_card_available_balance_presentation.dart';
import 'package:my_finance_app/features/account/debit_card_available_balance_read_source.dart';
import 'package:my_finance_app/features/account/debit_card_repository.dart';
import 'package:my_finance_app/features/transaction/auto_top_up_transaction_store.dart';
import 'package:my_finance_app/features/transaction/debit_card_available_balance_read_service.dart';
import 'package:my_finance_app/features/transaction/debit_card_purchase_authorization.dart';
import 'package:my_finance_app/features/transaction/debit_card_purchase_authorization_service.dart';
import 'package:my_finance_app/features/transaction/debit_card_settlement.dart';
import 'package:my_finance_app/features/transaction/debit_card_settlement_confirmation.dart';
import 'package:my_finance_app/features/transaction/debit_card_settlement_confirmation_service.dart';
import 'package:my_finance_app/features/transaction/transaction_record.dart';
import 'package:my_finance_app/features/transaction/transaction_repository.dart';
import 'package:my_finance_app/features/transaction/transaction_store.dart';
import 'package:my_finance_app/features/transaction/transaction_type.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('Schema V18 adds immutable authorization audit storage', () async {
    final db = await _openAuthorizationDatabase();
    addTearDown(db.close);

    final tables = (await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table'",
    ))
        .map((row) => row['name'])
        .whereType<String>()
        .toSet();

    expect(canonicalProductionSchemaVersion, 18);
    expect(tables, contains('debit_card_authorization_audits'));
    final columns = (await db.rawQuery(
      'PRAGMA table_info(debit_card_authorization_audits)',
    ))
        .map((row) => row['name'])
        .whereType<String>()
        .toSet();
    expect(
      columns,
      containsAll(<String>{
        'request_id',
        'payload_fingerprint',
        'transaction_id',
        'settlement_id',
        'available_before',
        'available_after',
      }),
    );
  });

  test('sufficient funds atomically persist expense settlement and audit', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final request = _request(amount: 300);

    final receipt = await service.authorize(request);

    expect(receipt.replayed, isFalse);
    expect(receipt.audit.ledgerBalanceBefore, 1000);
    expect(receipt.audit.reservedBefore, 0);
    expect(receipt.audit.availableBefore, 1000);
    expect(receipt.audit.availableAfter, 700);
    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
    expect(
      (await db.query('debit_card_settlements')).single['status'],
      DebitCardSettlementStatus.pending.name,
    );
  });

  test('reviewed debit replay reports no new write and preserves authorization',
      () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final store = AutoTopUpTransactionStore.forTesting(
        TransactionRepository.forTesting(db));
    final source = _request(amount: 300).transaction;
    await store.insertReviewedExpense(source, expectedAccountId: 'debit-1');
    final rows = await db.query('transactions');
    final settlements = await db.query('debit_card_settlements');
    final audits = await db.query('debit_card_authorization_audits');
    expect(rows, hasLength(1));
    expect(settlements, hasLength(1));
    expect(audits, hasLength(1));
    await expectLater(
      store.insertReviewedExpense(source, expectedAccountId: 'debit-1'),
      throwsA(isA<ReviewedDraftAlreadyRecorded>()),
    );
    expect(await db.query('transactions'), rows);
    expect(await db.query('debit_card_settlements'), settlements);
    expect(await db.query('debit_card_authorization_audits'), audits);
  });

  test('insufficient funds write no financial or audit rows', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 250);
    addTearDown(db.close);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );

    await expectLater(
      service.authorize(_request(amount: 300)),
      throwsA(
        isA<DebitCardPurchaseAuthorizationException>()
            .having(
              (error) => error.code,
              'code',
              DebitCardPurchaseAuthorizationErrorCode
                  .insufficientAvailableBalance,
            )
            .having(
              (error) => error.availableBalance,
              'availableBalance',
              250,
            ),
      ),
    );

    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('renamed bank retains negative correction before authorization',
      () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccountEvent(AccountEventRecord(
      id: 'historical-negative',
      accountId: 'bank-1',
      accountName: '薪轉銀行',
      eventType: 'balance_correction',
      amount: -800,
      currency: CurrencyCode.twd,
      exchangeRateToBase: 1,
      occurredAt: DateTime.utc(2026, 7, 1),
    ));
    await repo.upsertAccount(const AccountRecord(
      id: 'bank-1',
      name: '新薪轉銀行',
      type: AccountType.bank,
      initialBalance: 1000,
      sortOrder: 10,
    ));
    final before = await db.query('account_events');
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    await expectLater(
      service.authorize(_request(amount: 300)),
      throwsA(
        isA<DebitCardPurchaseAuthorizationException>()
            .having(
              (error) => error.code,
              'code',
              DebitCardPurchaseAuthorizationErrorCode
                  .insufficientAvailableBalance,
            )
            .having((error) => error.availableBalance, 'availableBalance', 200),
      ),
    );
    expect(await db.query('account_events'), before);
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('renamed bank keeps positive correction and authorizes valid purchase',
      () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccountEvent(AccountEventRecord(
      id: 'historical-positive',
      accountId: 'bank-1',
      accountName: '薪轉銀行',
      eventType: 'balance_correction',
      amount: 500,
      currency: CurrencyCode.twd,
      exchangeRateToBase: 1,
      occurredAt: DateTime.utc(2026, 7, 1),
    ));
    await repo.upsertAccount(const AccountRecord(
      id: 'bank-1',
      name: '新薪轉銀行',
      type: AccountType.bank,
      initialBalance: 1000,
      sortOrder: 10,
    ));
    final before = await db.query('account_events');
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final receipt = await service.authorize(_request(amount: 1200));
    expect(receipt.audit.ledgerBalanceBefore, 1500);
    expect(receipt.audit.availableAfter, 300);
    expect(await db.query('account_events'), before);
    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
  });

  test('reused historical bank label cannot borrow another owner correction',
      () async {
    final db = await _openAuthorizationDatabase(bankBalance: 100);
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccount(const AccountRecord(
      id: 'other-bank',
      name: '舊銀行',
      type: AccountType.bank,
      initialBalance: 0,
      sortOrder: 30,
    ));
    await repo.upsertAccountEvent(AccountEventRecord(
      id: 'other-positive',
      accountId: 'other-bank',
      accountName: '舊銀行',
      eventType: 'balance_correction',
      amount: 1000,
      currency: CurrencyCode.twd,
      exchangeRateToBase: 1,
      occurredAt: DateTime.utc(2026, 7, 1),
    ));
    await repo.upsertAccount(const AccountRecord(
      id: 'other-bank',
      name: '已更名銀行',
      type: AccountType.bank,
      initialBalance: 0,
      sortOrder: 30,
    ));
    await repo.upsertAccount(const AccountRecord(
      id: 'bank-1',
      name: '舊銀行',
      type: AccountType.bank,
      initialBalance: 100,
      sortOrder: 10,
    ));
    final before = await db.query('account_events');
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    await expectLater(
      service.authorize(_request(amount: 300)),
      throwsA(
        isA<DebitCardPurchaseAuthorizationException>()
            .having(
              (error) => error.code,
              'code',
              DebitCardPurchaseAuthorizationErrorCode
                  .insufficientAvailableBalance,
            )
            .having((error) => error.availableBalance, 'availableBalance', 100),
      ),
    );
    expect(await db.query('account_events'), before);
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('bank and card presentation use stable event owner after real renames',
      () async {
    final db = await _openAuthorizationDatabase(bankBalance: 400);
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccount(const AccountRecord(
      id: 'other-bank',
      name: '舊銀行',
      type: AccountType.bank,
      initialBalance: 0,
      sortOrder: 30,
    ));
    await repo.upsertAccountEvent(AccountEventRecord(
      id: 'foreign-credit',
      accountId: 'other-bank',
      accountName: '舊銀行',
      eventType: 'balance_correction',
      amount: 1000,
      currency: CurrencyCode.twd,
      exchangeRateToBase: 1,
      occurredAt: DateTime.utc(2026, 7, 1),
    ));
    await repo.upsertAccount(const AccountRecord(
      id: 'other-bank',
      name: '已更名銀行',
      type: AccountType.bank,
      initialBalance: 0,
      sortOrder: 30,
    ));
    await repo.upsertAccountEvent(AccountEventRecord(
      id: 'owned-debit',
      accountId: 'bank-1',
      accountName: '薪轉銀行',
      eventType: 'balance_correction',
      amount: -100,
      currency: CurrencyCode.twd,
      exchangeRateToBase: 1,
      occurredAt: DateTime.utc(2026, 7, 1),
    ));
    const renamed = AccountRecord(
      id: 'bank-1',
      name: '舊銀行',
      type: AccountType.bank,
      initialBalance: 400,
      sortOrder: 10,
    );
    await repo.upsertAccount(renamed);
    final source = AccountRepositoryDebitCardAvailableBalanceReadSource(repo);
    final read = DebitCardAvailableBalanceReadService(source: source);
    final presentation = DebitCardAvailableBalancePresentationService(
      source: source,
      readService: read,
    );
    final card = (await source.listAccounts()).singleWhere(
      (account) => account.id == 'debit-1',
    );
    final before = await db.query('account_events');
    final bankView = (await presentation.load(renamed))!;
    final cardView = (await presentation.load(card))!;
    for (final view in [bankView, cardView]) {
      expect(view.linkedBankAccount.id, renamed.id);
      expect(view.snapshot.ledgerBalance, 300);
      expect(view.snapshot.availableBalance, 300);
    }
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final receipt = await service.authorize(_request(amount: 300));
    expect(receipt.audit.availableBefore, 300);
    expect(receipt.audit.availableAfter, 0);
    final afterBank = (await presentation.load(renamed))!;
    final afterCard = (await presentation.load(card))!;
    for (final view in [afterBank, afterCard]) {
      expect(view.snapshot.ledgerBalance, 300);
      expect(view.snapshot.reservedPendingAmount, 300);
      expect(view.snapshot.availableBalance, 0);
    }
    expect(await db.query('account_events'), before);
    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
  });

  test('repository-backed displayed balance agrees with actual authorization after renamed bank correction', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    await db.insert('account_events', AccountEventRecord(
      id: 'owned-negative', accountId: 'bank-1', accountName: 'Old bank name',
      eventType: 'balance_correction', amount: -750, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    ).toMap());
    final before = await db.query('account_events');
    final read = DebitCardAvailableBalanceReadService(
      source: AccountRepositoryDebitCardAvailableBalanceReadSource(
        AccountRepository.forMemoryFixture(db),
      ),
    );
    final snapshot = await read.load('debit-1');
    expect(snapshot.ledgerBalance, 250);
    expect(snapshot.availableBalance, 250);
    expect(snapshot.canAuthorize(300), isFalse);
    final authorization = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    await expectLater(
      authorization.authorize(_request(amount: 300)),
      throwsA(isA<DebitCardPurchaseAuthorizationException>()
        .having((e) => e.code, 'code',
          DebitCardPurchaseAuthorizationErrorCode.insufficientAvailableBalance)
        .having((e) => e.availableBalance, 'availableBalance', 250)),
    );
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
    expect(await db.query('account_events'), before);
  });

  test('repository-backed display excludes foreign historical label and preserves own credit', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 200);
    addTearDown(db.close);
    const other = AccountRecord(
      id: 'other-bank', name: 'Different current name', type: AccountType.bank,
      initialBalance: 1000, sortOrder: 30,
    );
    await db.insert('accounts', other.toMap());
    await db.insert('account_events', AccountEventRecord(
      id: 'owned-positive', accountId: 'bank-1', accountName: 'Old bank name',
      eventType: 'balance_correction', amount: 400, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    ).toMap());
    await db.insert('account_events', AccountEventRecord(
      id: 'foreign-negative', accountId: other.id, accountName: '薪轉銀行',
      eventType: 'balance_correction', amount: -100, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    ).toMap());
    final read = DebitCardAvailableBalanceReadService(
      source: AccountRepositoryDebitCardAvailableBalanceReadSource(
        AccountRepository.forMemoryFixture(db),
      ),
    );
    final snapshot = await read.load('debit-1');
    expect(snapshot.ledgerBalance, 600);
    expect(snapshot.availableBalance, 600);
    expect(snapshot.canAuthorize(500), isTrue);
    expect(await _count(db, 'transactions'), 0);
    final authorization = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final receipt = await authorization.authorize(_request(amount: 500));
    expect(receipt.audit.ledgerBalanceBefore, snapshot.ledgerBalance);
    expect(receipt.audit.availableBefore, snapshot.availableBalance);
    expect(receipt.audit.availableAfter, 100);
    final after = await read.load('debit-1');
    expect(after.ledgerBalance, 600);
    expect(after.reservedPendingAmount, 500);
    expect(after.availableBalance, 100);
  });



  test('actual settlement confirmation cannot split available balance reads', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    await createCanonicalProductionV19Tables(db);
    final authorization = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    await authorization.authorize(_request(amount: 300));
    final confirmation = DebitCardSettlementConfirmationService(
      databaseProvider: () async => db,
    );
    var confirmed = false;
    Future<void> confirmOnce() async {
      if (confirmed) return;
      await confirmation.confirm(DebitCardSettlementConfirmationRequest(
        requestId: 'confirmation-1',
        settlementId: 'settlement-1',
        transferTransactionId: 'settlement-transfer-1',
        confirmedAt: DateTime.utc(2026, 7, 7, 10),
      ));
      confirmed = true;
    }

    final source = _SettlementInterleaveReadSource(
      AccountRepository.forMemoryFixture(db),
      confirmOnce,
    );
    final read = DebitCardAvailableBalanceReadService(source: source);
    final first = await read.load('debit-1');
    // Before confirmation: ledger1000 and pending300. After confirmation:
    // ledger700 and pending0. Both coherent states produce available700.
    // The prior sequential implementation confirms after its ledger read
    // but before pending read, incorrectly displaying available1000.
    expect(first.availableBalance, 700);
    expect(confirmed, isFalse);
    expect(first.ledgerBalance, 1000);
    expect(first.reservedPendingAmount, 300);
    await confirmOnce();
    final after = await read.load('debit-1');
    expect(after.ledgerBalance, 700);
    expect(after.reservedPendingAmount, 0);
    expect(after.availableBalance, 700);
    expect(await _count(db, 'transactions'), 2);
    expect(await _count(db, 'debit_card_settlements'), 1);
  });

  test('unscoped and scoped stable event reads use formal canonical ownership', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    const other = AccountRecord(
      id: 'other-bank',
      name: '另一銀行',
      initialBalance: 0,
      type: AccountType.bank,
      sortOrder: 30,
    );
    await db.insert('accounts', other.toMap());
    await db.insert('account_events', AccountEventRecord(
      id: 'owned-historical', accountId: 'bank-1', accountName: 'Old bank label',
      eventType: 'balance_correction', amount: -100, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    ).toMap());
    await db.insert('account_events', AccountEventRecord(
      id: 'foreign-historical', accountId: other.id, accountName: '薪轉銀行',
      eventType: 'balance_correction', amount: 500, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    ).toMap());
    final before = await db.query('account_events');
    final source = AccountRepositoryDebitCardAvailableBalanceReadSource(
      AccountRepository.forMemoryFixture(db),
    );
    final unscoped = await source.listAccountEventsById('bank-1');
    final scoped = await source.withDebitCardSnapshot((bound) async {
      return (bound as StableDebitCardAccountEventReadSource)
          .listAccountEventsById('bank-1');
    });
    expect(unscoped.map((event) => event.id),
        ['initial-bank-1', 'owned-historical']);
    expect(scoped.map((event) => event.toMap()),
        unscoped.map((event) => event.toMap()));
    expect(await source.listAccountEventsById(''), isEmpty);
    expect(await source.listAccountEventsById('missing'), isEmpty);
    expect(await db.query('account_events'), before);
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('actual snapshot excludes debit authorization committed after earlier reads until next load', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final source = AccountRepositoryDebitCardAvailableBalanceReadSource(
      AccountRepository.forMemoryFixture(db),
    );
    final authorization = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final request = _request(amount: 300);
    final DebitCardSnapshotReadSource snapshotSource = source;
    Future<void>? write;
    var committedInside = false;
    var pendingInside = -1;
    try {
      await snapshotSource.withDebitCardSnapshot<void>((scoped) async {
        final accounts = await scoped.listAccounts(includeArchived: true);
        expect(accounts.any((a) => a.id == 'bank-1'), isTrue);
        final profile = await scoped.getDebitCardProfile('debit-1');
        expect(profile?.linkedBankAccountId, 'bank-1');
        final stable = scoped as StableDebitCardAccountEventReadSource;
        final events = await stable.listAccountEventsById('bank-1');
        expect(events.single.amount, 1000);
        final transactions = await scoped.listAccountTransactions('薪轉銀行');
        expect(transactions, isEmpty);
        // The actual writer is queued against the same synthetic connection.
        // Do not await its result while holding a working read transaction.
        write = authorization.authorize(request).then<void>((_) {
          committedInside = true;
        });
        await Future.any<void>([
          write!,
          Future<void>.delayed(const Duration(seconds: 1)),
        ]);
        pendingInside = (await scoped.listPendingDebitCardSettlements()).length;
        expect(committedInside, isFalse,
          reason: 'authorization must wait until the snapshot callback completes');
      });
    } finally {
      await write;
    }
    expect(pendingInside, 0);
    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
    final after = await DebitCardAvailableBalanceReadService(source: source)
      .load('debit-1');
    expect(after.ledgerBalance, 1000);
    expect(after.reservedPendingAmount, 300);
    expect(after.availableBalance, 700);
  });

  for (final bankContext in [false, true]) {
    test('actual profile relink cannot mismatch presentation (bank=$bankContext)',
        () async {
      final db = await _openAuthorizationDatabase(bankBalance: 1000);
      addTearDown(db.close);
      final repo = AccountRepository.forMemoryFixture(db);
      const bankB = AccountRecord(
        id: 'bank-b',
        name: '另一銀行',
        type: AccountType.bank,
        initialBalance: 2500,
        sortOrder: 30,
      );
      await repo.upsertAccount(bankB);
      final accounts = await repo.listAccounts();
      final bankA = accounts.singleWhere((account) => account.id == 'bank-1');
      final card = accounts.singleWhere((account) => account.id == 'debit-1');

      var relinked = false;
      Future<void> relinkOnce() async {
        if (relinked) return;
        await DebitCardRepository(db).upsertProfile(
          DebitCardAccountProfile.link(
            debitCardAccountId: card.id,
            linkedBankAccount: bankB,
            debitCardCurrency: card.currency,
          ),
        );
        relinked = true;
      }
      final source = _ProfileRelinkReadSource(repo, relinkOnce);
      final presentation = DebitCardAvailableBalancePresentationService(
        source: source,
        readService: DebitCardAvailableBalanceReadService(source: source),
      );

      final first = (await presentation.load(bankContext ? bankA : card))!;
      expect(first.linkedBankAccount.id, bankA.id);
      expect(first.snapshot.linkedBankAccountId, bankA.id);
      expect(first.snapshot.availableBalance, 1000);
      expect(relinked, isFalse);

      await relinkOnce();
      final oldBank = await presentation.load(bankA);
      expect(oldBank, isNull);
      for (final viewed in [bankB, card]) {
        final after = (await presentation.load(viewed))!;
        expect(after.linkedBankAccount.id, bankB.id);
        expect(after.snapshot.linkedBankAccountId, bankB.id);
        expect(after.snapshot.availableBalance, 2500);
      }
      expect(await _count(db, 'transactions'), 0);
      expect(await _count(db, 'debit_card_settlements'), 0);
      expect(await _count(db, 'debit_card_authorization_audits'), 0);
    });
  }

  // Two distinct (name, suffix) pairs can render the same ledger label.
  // Include archived rows because their historical transactions remain visible.
  for (final target in ['bank-1', 'debit-1']) {
    for (final archived in [false, true]) {
      test('ambiguous $target label (archived=$archived) writes no rows',
          () async {
        final db = await _openAuthorizationDatabase(bankBalance: 1000);
        addTearDown(db.close);
        final original = AccountRecord.fromMap(
          (await db.query('accounts', where: 'id = ?', whereArgs: [target]))
              .single,
        );
        final composed = original.copyWith(suffix: '1234');
        await db.update('accounts', composed.toMap(),
            where: 'id = ?', whereArgs: [target]);
        await db.insert('accounts', AccountRecord(
          id: 'collision',
          name: composed.displayName,
          type: AccountType.cash,
          initialBalance: 0,
          sortOrder: 99,
          isArchived: archived,
        ).toMap());
        final baseRequest = _request(amount: 100);
        final request = DebitCardPurchaseAuthorizationRequest(
          requestId: baseRequest.requestId,
          settlementId: baseRequest.settlementId,
          debitCardAccountId: baseRequest.debitCardAccountId,
          requestedAt: baseRequest.requestedAt,
          transaction: target == 'debit-1'
              ? baseRequest.transaction.copyWith(accountName: composed.displayName)
              : baseRequest.transaction,
        );
        final before = await db.query('account_events');
        final service = DebitCardPurchaseAuthorizationService(
          databaseProvider: () async => db,
        );
        await expectLater(
          service.authorize(request),
          throwsA(isA<DebitCardPurchaseAuthorizationException>()
              .having((e) => e.code, 'code',
                  DebitCardPurchaseAuthorizationErrorCode.invalidRequest)
              .having((e) => e.message, 'message',
                  contains('Account display name is ambiguous'))),
        );
        expect(await _count(db, 'transactions'), 0);
        expect(await _count(db, 'debit_card_settlements'), 0);
        expect(await _count(db, 'debit_card_authorization_audits'), 0);
        expect(await db.query('account_events'), before);

        final source = AccountRepositoryDebitCardAvailableBalanceReadSource(
          AccountRepository.forMemoryFixture(db),
        );
        final read = DebitCardAvailableBalanceReadService(source: source);
        final presentation = DebitCardAvailableBalancePresentationService(
          source: source,
          readService: read,
        );
        final viewed = (await source.listAccounts()).where(
          (account) => ['bank-1', 'debit-1'].contains(account.id),
        );
        expect(viewed, hasLength(2));
        for (final account in viewed) {
          await expectLater(
            presentation.load(account),
            throwsA(isA<DebitCardAvailableBalanceReadException>().having(
              (error) => error.code,
              'code',
              DebitCardAvailableBalanceReadErrorCode.ambiguousAccountLabel,
            )),
          );
        }
        expect(await _count(db, 'transactions'), 0);
        expect(await _count(db, 'debit_card_settlements'), 0);
        expect(await _count(db, 'debit_card_authorization_audits'), 0);
        expect(await db.query('account_events'), before);
      });
    }
  }

  test('foreign owner historical initial event cannot reset linked bank funds', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 100);
    addTearDown(db.close);
    const other = AccountRecord(
      id: 'other-bank', name: 'Different current name', type: AccountType.bank,
      initialBalance: 5000, sortOrder: 30,
    );
    await db.insert('accounts', other.toMap());
    await db.insert('account_events', AccountEventRecord(
      id: 'other-initial', accountId: other.id, accountName: '薪轉銀行',
      eventType: 'initial_balance', amount: 5000, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2001),
    ).toMap());
    final before = await db.query('account_events');
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    await expectLater(
      service.authorize(_request(amount: 300)),
      throwsA(isA<DebitCardPurchaseAuthorizationException>()
        .having((e) => e.code, 'code',
          DebitCardPurchaseAuthorizationErrorCode.insufficientAvailableBalance)
        .having((e) => e.availableBalance, 'availableBalance', 100)),
    );
    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
    expect(await db.query('account_events'), before);
  });

  test('owned stale-label correction funds purchase without foreign label deduction', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 200);
    addTearDown(db.close);
    const other = AccountRecord(
      id: 'other-bank', name: 'Different current name', type: AccountType.bank,
      initialBalance: 1000, sortOrder: 30,
    );
    await db.insert('accounts', other.toMap());
    await db.insert('account_events', AccountEventRecord(
      id: 'owned-positive', accountId: 'bank-1', accountName: 'Old bank name',
      eventType: 'balance_correction', amount: 400, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    ).toMap());
    await db.insert('account_events', AccountEventRecord(
      id: 'foreign-negative', accountId: other.id, accountName: '薪轉銀行',
      eventType: 'balance_correction', amount: -100, currency: CurrencyCode.twd,
      exchangeRateToBase: 1, occurredAt: DateTime.utc(2026, 7, 1),
    ).toMap());
    final before = await db.query('account_events');
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final result = await service.authorize(_request(amount: 500));
    expect(result.replayed, isFalse);
    expect(result.audit.ledgerBalanceBefore, 600);
    expect(result.audit.availableBefore, 600);
    expect(result.audit.availableAfter, 100);
    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
    expect(await db.query('account_events'), before);
  });

  test('failure after transaction insert rolls back every success row', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
      writeStageHook: (stage) async {
        if (stage == DebitCardAuthorizationWriteStage.afterTransactionInsert) {
          throw StateError('injected failure');
        }
      },
    );

    await expectLater(
      service.authorize(_request(amount: 100)),
      throwsA(isA<StateError>()),
    );

    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('failure after settlement insert rolls back every success row', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
      writeStageHook: (stage) async {
        if (stage == DebitCardAuthorizationWriteStage.afterSettlementInsert) {
          throw StateError('injected failure');
        }
      },
    );

    await expectLater(
      service.authorize(_request(amount: 100)),
      throwsA(isA<StateError>()),
    );

    expect(await _count(db, 'transactions'), 0);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('shared-bank pending reservations participate in final check', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    await _insertSecondDebitCardReservation(db, amount: 800);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );

    await expectLater(
      service.authorize(_request(amount: 250)),
      throwsA(
        isA<DebitCardPurchaseAuthorizationException>()
            .having(
              (error) => error.code,
              'code',
              DebitCardPurchaseAuthorizationErrorCode
                  .insufficientAvailableBalance,
            )
            .having(
              (error) => error.availableBalance,
              'availableBalance',
              200,
            ),
      ),
    );

    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('same request and payload replay returns original receipt once', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final firstRequest = _request(amount: 300);
    final replayRequest = DebitCardPurchaseAuthorizationRequest(
      requestId: firstRequest.requestId,
      settlementId: firstRequest.settlementId,
      debitCardAccountId: firstRequest.debitCardAccountId,
      transaction: firstRequest.transaction,
      requestedAt: firstRequest.requestedAt.add(const Duration(minutes: 5)),
    );

    final first = await service.authorize(firstRequest);
    final replay = await service.authorize(replayRequest);

    expect(first.replayed, isFalse);
    expect(replay.replayed, isTrue);
    expect(replay.audit.requestId, first.audit.requestId);
    expect(replay.settlement.id, first.settlement.id);
    expect(replay.settlement.authorizedAt, first.settlement.authorizedAt);
    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
  });

  test('same request key with changed payload fails closed', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final original = _request(amount: 300);
    await service.authorize(original);
    final changed = DebitCardPurchaseAuthorizationRequest(
      requestId: original.requestId,
      settlementId: original.settlementId,
      debitCardAccountId: original.debitCardAccountId,
      transaction: original.transaction.copyWith(amount: 301),
      requestedAt: original.requestedAt,
    );

    await expectLater(
      service.authorize(changed),
      throwsA(
        isA<DebitCardPurchaseAuthorizationException>().having(
          (error) => error.code,
          'code',
          DebitCardPurchaseAuthorizationErrorCode.replayConflict,
        ),
      ),
    );

    expect(await _count(db, 'transactions'), 1);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
  });

  test('authorized transactions cannot be edited or deleted directly', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final service = DebitCardPurchaseAuthorizationService(
      databaseProvider: () async => db,
    );
    final request = _request(amount: 100);
    await service.authorize(request);

    expect(await service.isAuthorizedTransaction(request.transaction.id), isTrue);
    await expectLater(
      service.requireMutableTransaction(request.transaction.id),
      throwsA(
        isA<DebitCardPurchaseAuthorizationException>().having(
          (error) => error.code,
          'code',
          DebitCardPurchaseAuthorizationErrorCode
              .authorizedTransactionImmutable,
        ),
      ),
    );
  });
}

DebitCardPurchaseAuthorizationRequest _request({required double amount}) {
  return DebitCardPurchaseAuthorizationRequest(
    requestId: 'request-1',
    settlementId: 'settlement-1',
    debitCardAccountId: 'debit-1',
    requestedAt: DateTime.utc(2026, 7, 3, 10),
    transaction: TransactionRecord(
      id: 'purchase-1',
      type: TransactionType.expense,
      amount: amount,
      category: '餐飲',
      occurredAt: DateTime.utc(2026, 7, 3, 9, 30),
      accountName: '日常簽帳卡',
      memberName: '自己',
      merchantName: '商店',
      tagName: '日常',
      note: '',
      currency: CurrencyCode.twd,
      exchangeRateToBase: 1,
    ),
  );
}

Future<Database> _openAuthorizationDatabase({
  double bankBalance = 0,
}) async {
  final db = await openDatabase(
    inMemoryDatabasePath,
    onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
  );
  await _createCoreTables(db);
  await createCanonicalProductionV18Tables(db);
  const bank = AccountRecord(
    id: 'bank-1',
    name: '薪轉銀行',
    type: AccountType.bank,
    initialBalance: 0,
    sortOrder: 10,
  );
  const debit = AccountRecord(
    id: 'debit-1',
    name: '日常簽帳卡',
    type: AccountType.debitCard,
    initialBalance: 0,
    sortOrder: 20,
  );
  await db.insert('accounts', bank.toMap());
  await db.insert('accounts', debit.toMap());
  await db.insert(
    'account_events',
    AccountEventRecord(
      id: 'initial-bank-1',
      accountId: bank.id,
      accountName: bank.displayName,
      eventType: 'initial_balance',
      amount: bankBalance,
      currency: CurrencyCode.twd,
      exchangeRateToBase: 1,
      occurredAt: DateTime.utc(2000),
      note: 'initial',
    ).toMap(),
  );
  await DebitCardRepository(db).upsertProfile(
    DebitCardAccountProfile.link(
      debitCardAccountId: debit.id,
      linkedBankAccount: bank,
      debitCardCurrency: CurrencyCode.twd,
    ),
  );
  return db;
}

Future<void> _insertSecondDebitCardReservation(
  Database db, {
  required double amount,
}) async {
  const bank = AccountRecord(
    id: 'bank-1',
    name: '薪轉銀行',
    type: AccountType.bank,
    initialBalance: 0,
    sortOrder: 10,
  );
  const debit = AccountRecord(
    id: 'debit-2',
    name: '共用簽帳卡',
    type: AccountType.debitCard,
    initialBalance: 0,
    sortOrder: 30,
  );
  await db.insert('accounts', debit.toMap());
  await DebitCardRepository(db).upsertProfile(
    DebitCardAccountProfile.link(
      debitCardAccountId: debit.id,
      linkedBankAccount: bank,
      debitCardCurrency: CurrencyCode.twd,
    ),
  );
  final transaction = TransactionRecord(
    id: 'existing-purchase',
    type: TransactionType.expense,
    amount: amount,
    category: '購物',
    occurredAt: DateTime.utc(2026, 7, 2),
    accountName: debit.displayName,
    memberName: '自己',
    merchantName: '',
    tagName: '',
    note: '',
  );
  await db.insert('transactions', transaction.toMap());
  await DebitCardRepository(db).upsertSettlement(
    DebitCardPendingSettlement.authorize(
      id: 'existing-settlement',
      debitCardAccountId: debit.id,
      linkedBankAccountId: bank.id,
      transactionId: transaction.id,
      amount: amount,
      currency: CurrencyCode.twd,
      authorizedAt: DateTime.utc(2026, 7, 2),
    ),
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
      currency_code TEXT NOT NULL DEFAULT 'TWD',
      exchange_rate_to_base REAL NOT NULL DEFAULT 1,
      base_amount REAL NOT NULL DEFAULT 0,
      occurred_at TEXT NOT NULL,
      note TEXT NOT NULL DEFAULT '',
      created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
    )
  ''');
}

/// Legacy sequential boundary: a real atomic confirmation immediately after
/// the transaction population has been read. The new production snapshot
/// bypasses this legacy callback by querying the bound SQLite executor.
class _SettlementInterleaveReadSource
    extends AccountRepositoryDebitCardAvailableBalanceReadSource {
  const _SettlementInterleaveReadSource(super.repository, this.interleave);

  final Future<void> Function() interleave;

  @override
  Future<List<TransactionRecord>> listAccountTransactions(
    String accountName,
  ) async {
    final rows = await super.listAccountTransactions(accountName);
    await interleave();
    return rows;
  }
}

/// Reproduces the old metadata-to-financial-read gap using an actual SQLite
/// profile write after the old profile has been returned from the DB query.
class _ProfileRelinkReadSource
    extends AccountRepositoryDebitCardAvailableBalanceReadSource {
  const _ProfileRelinkReadSource(super.repository, this.relink);

  final Future<void> Function() relink;

  @override
  Future<DebitCardAccountProfile?> getDebitCardProfile(String accountId) async {
    final profile = await super.getDebitCardProfile(accountId);
    if (accountId == 'debit-1') await relink();
    return profile;
  }
}

Future<int> _count(Database db, String tableName) async {
  final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM $tableName');
  return (rows.single['c'] as num).toInt();
}
