import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/account/account_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Exact current account_repository.dart canonical table definitions, instantiated
// only in a disposable SQLite :memory: fixture. No migration or real DB.
Future<Database> openFixture() async {
  final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  await db.execute('''
      CREATE TABLE IF NOT EXISTS accounts (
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
      CREATE TABLE IF NOT EXISTS account_events (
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
  return db;
}

const account = AccountRecord(
  id: 'stable-id', name: 'Original', type: AccountType.bank,
  initialBalance: 100, sortOrder: 1,
);
const changed = AccountRecord(
  id: 'stable-id', name: 'Renamed', type: AccountType.bank,
  initialBalance: 250, sortOrder: 2,
);

Future<void> blockInitialEvent(Database db) async {
  await db.execute('''
    CREATE TRIGGER fail_initial_event BEFORE INSERT ON account_events
    WHEN NEW.id = 'initial-stable-id'
    BEGIN SELECT RAISE(ABORT, 'synthetic initial event failure'); END
  ''');
}

void main() {
  setUpAll(sqfliteFfiInit);

  test('normal account insert and edit retain stable initial event identity',
      () async {
    final db = await openFixture();
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    expect(await repo.database, same(db));
    await repo.upsertAccount(account);
    expect((await db.query('accounts')).single['initial_balance'], 100);
    final original = (await repo.listAccountEvents(account.displayName)).single;
    expect(original.id, 'initial-stable-id');
    expect(original.accountId, account.id);
    expect(original.eventType, 'initial_balance');
    expect(original.amount, 100);
    await repo.upsertAccount(changed);
    final accounts = await db.query('accounts');
    expect(accounts, hasLength(1));
    expect(accounts.single['id'], account.id);
    expect(accounts.single['name'], 'Renamed');
    expect(accounts.single['initial_balance'], 250);
    final events = await repo.listAccountEvents(changed.displayName);
    expect(events, hasLength(1));
    expect(events.single.id, original.id);
    expect(events.single.accountId, account.id);
    expect(await db.query('account_events', where: 'account_id = ?',
      whereArgs: [account.id]), hasLength(1));
    expect(events.single.accountName, 'Renamed');
    expect(events.single.amount, 250);
  });

  test('initial event insert failure rolls back new account row', () async {
    final db = await openFixture();
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await blockInitialEvent(db);
    await expectLater(repo.upsertAccount(account), throwsA(isA<DatabaseException>()));
    expect(await db.query('accounts'), isEmpty);
    expect(await db.query('account_events'), isEmpty);
  });

  test('initial event replacement failure rolls back entire account edit', () async {
    final db = await openFixture();
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccount(account);
    final originalAccounts = await db.query('accounts');
    final originalEvents = await db.query('account_events',
      columns: ['*', 'rowid AS original_rowid']);
    await blockInitialEvent(db);
    await expectLater(repo.upsertAccount(changed), throwsA(isA<DatabaseException>()));
    expect(await db.query('accounts'), originalAccounts);
    expect(await db.query('account_events',
      columns: ['*', 'rowid AS original_rowid']), originalEvents);
  });

  test('fixture rejects disk before touching account or event tables', () async {
    final dir = await Directory.systemTemp.createTemp('account-fixture-disk-');
    addTearDown(() => dir.delete(recursive: true));
    final db = await databaseFactoryFfi.openDatabase('${dir.path}/disposable.sqlite');
    addTearDown(db.close);
    expect(() => AccountRepository.forMemoryFixture(db), throwsStateError);
    expect(await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'"), isEmpty);
  });
}
