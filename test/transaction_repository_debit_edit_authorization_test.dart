import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/database/production_schema_v18.dart';
import 'package:my_finance_app/features/account/account_event_record.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/account/debit_card_account_profile.dart';
import 'package:my_finance_app/features/account/debit_card_repository.dart';
import 'package:my_finance_app/features/transaction/transaction_record.dart';
import 'package:my_finance_app/features/transaction/transaction_repository.dart';
import 'package:my_finance_app/features/transaction/transaction_type.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  for (final label in ['日常簽帳卡', ' 日常簽帳卡 ']) {
    test('income-to-debit expense edit requires authorization: $label', () async {
      final db = await _openAuthorizationDatabase(bankBalance: 1000);
      addTearDown(db.close);
      final repo = TransactionRepository.forTesting(db);
      final original = _ordinary(TransactionType.income);
      await repo.insert(original);
      final before = await db.query('transactions', columns: ['*', 'rowid AS original_rowid']);
      await expectLater(
        repo.update(original.copyWith(
          accountName: label,
          type: TransactionType.expense,
          amount: 200,
        )),
        throwsA(isA<StateError>().having(
          (error) => error.message,
          'message',
          contains('須重新新增並完成授權'),
        )),
      );
      expect(await db.query('transactions', columns: ['*', 'rowid AS original_rowid']), before);
      expect(await _count(db, 'debit_card_settlements'), 0);
      expect(await _count(db, 'debit_card_authorization_audits'), 0);
    });
  }

  test('ordinary expense cannot become debit expense without authorization, but normal edit succeeds', () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final repo = TransactionRepository.forTesting(db);
    final ordinary = _ordinary(TransactionType.expense).copyWith(
      id: 'ordinary-edit',
      accountName: '薪轉銀行',
    );
    await repo.insert(ordinary);
    final original = await db.query('transactions');
    final beforeEvents = await db.query('account_events');
    final unauthorized = ordinary.copyWith(
      accountName: '日常簽帳卡',
      amount: 200,
    );
    await expectLater(repo.update(unauthorized), throwsA(isA<StateError>()));
    expect(await db.query('transactions'), original);
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
    expect(await db.query('account_events'), beforeEvents);
    await repo.update(ordinary.copyWith(amount: 150, note: 'ordinary edit'));
    final edited = (await db.query('transactions')).single;
    expect(edited['id'], ordinary.id);
    expect(edited['account_name'], '薪轉銀行');
    expect(edited['amount'], 150);
    expect(edited['note'], 'ordinary edit');
    expect(await _count(db, 'debit_card_settlements'), 0);
    expect(await _count(db, 'debit_card_authorization_audits'), 0);
  });

  test('valid ordinary update retains identity and normal new debit authorization',
      () async {
    final db = await _openAuthorizationDatabase(bankBalance: 1000);
    addTearDown(db.close);
    final repo = TransactionRepository.forTesting(db);
    final original = _ordinary(TransactionType.expense);
    await repo.insert(original);
    await repo.update(original.copyWith(amount: 120));
    final updated = (await db.query('transactions')).single;
    expect(updated['id'], original.id);
    expect(updated['amount'], 120);
    expect(await _count(db, 'debit_card_settlements'), 0);
    await repo.insert(original.copyWith(
      id: 'authorized-new',
      accountName: '日常簽帳卡',
      amount: 50,
    ));
    expect(await _count(db, 'transactions'), 2);
    expect(await _count(db, 'debit_card_settlements'), 1);
    expect(await _count(db, 'debit_card_authorization_audits'), 1);
  });
}

TransactionRecord _ordinary(TransactionType type) => TransactionRecord(
  id: 'ordinary-1',
  type: type,
  amount: 100,
  category: '日常',
  occurredAt: DateTime.utc(2026, 7, 3),
  accountName: '薪轉銀行',
  memberName: '',
  merchantName: '',
  tagName: '',
  note: '',
);

// The following fixture uses the same actual canonical V18 schema initializer
// and core tables as the formal debit authorization regression.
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

Future<int> _count(Database db, String tableName) async {
  final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM $tableName');
  return (rows.single['c'] as num).toInt();
}
