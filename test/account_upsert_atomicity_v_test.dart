import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/account/account_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<Database> _fixture() async {
  final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  await db.execute('''
      CREATE TABLE accounts (
        id TEXT PRIMARY KEY, name TEXT NOT NULL, type TEXT NOT NULL,
        initial_balance REAL NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0, suffix TEXT NOT NULL DEFAULT '',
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
        note TEXT NOT NULL DEFAULT '', is_archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
  ''');
  await db.execute('''
      CREATE TABLE account_events (
        id TEXT PRIMARY KEY, account_id TEXT NOT NULL,
        account_name TEXT NOT NULL, event_type TEXT NOT NULL,
        amount REAL NOT NULL, currency_code TEXT NOT NULL DEFAULT 'TWD',
        exchange_rate_to_base REAL NOT NULL DEFAULT 1,
        base_amount REAL NOT NULL DEFAULT 0, occurred_at TEXT NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )
  ''');
  return db;
}

AccountRecord _account(String id, String name, double initial) => AccountRecord(
  id: id, name: name, type: AccountType.bank, initialBalance: initial, sortOrder: 10,
);

Future<void> _correction(Database db) async {
  await db.insert('account_events', {
    'id': 'independent-correction', 'account_id': 'a',
    'account_name': 'Old', 'event_type': 'balance_correction',
    'amount': -5.0, 'base_amount': -5.0, 'occurred_at': '2026-12-01',
    'note': 'existing correction',
  });
}

Future<List<Map<String, Object?>>> _events(Database db) =>
    db.query('account_events', orderBy: 'id');

void main() {
  setUpAll(sqfliteFfiInit);

  test('same stable account renamed and edited keeps one initial row and historical correction', () async {
    final db = await _fixture();
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccount(_account('a', 'Old', 20));
    await _correction(db);
    final correction = (await _events(db)).firstWhere(
        (row) => row['id'] == 'independent-correction');
    await repo.upsertAccount(_account('a', 'New', 40));
    final accounts = await db.query('accounts');
    expect(accounts, hasLength(1));
    expect(accounts.single['id'], 'a');
    expect(accounts.single['initial_balance'], 40);
    expect(accounts.single['name'], 'New');
    final events = await _events(db);
    expect(events, hasLength(2));
    final initial = events.singleWhere((row) => row['id'] == 'initial-a');
    expect(initial['account_id'], 'a');
    expect(initial['account_name'], 'New');
    expect(initial['event_type'], 'initial_balance');
    expect(initial['amount'], 40);
    expect(events.singleWhere((row) => row['id'] == 'independent-correction'),
        correction);
  });

  test('initial-event abort on existing account restores complete prior rows', () async {
    final db = await _fixture();
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccount(_account('a', 'Old', 20));
    await _correction(db);
    final oldAccounts = await db.query('accounts');
    final oldEvents = await _events(db);
    await db.execute("""
      CREATE TRIGGER fixture_abort_initial BEFORE INSERT ON account_events
      WHEN NEW.id = 'initial-a' BEGIN SELECT RAISE(ABORT, 'fixture abort'); END
    """);
    await expectLater(repo.upsertAccount(_account('a', 'New', 40)),
        throwsA(isA<DatabaseException>()));
    expect(await db.query('accounts'), oldAccounts);
    expect(await _events(db), oldEvents);
    await db.execute('DROP TRIGGER fixture_abort_initial');
    await repo.upsertAccount(_account('a', 'New', 40));
    expect((await db.query('accounts')).single['name'], 'New');
    expect((await _events(db)).singleWhere((r) => r['id'] == 'initial-a')['amount'], 40);
  });

  test('initial-event abort on new account leaves no new row or unrelated change', () async {
    final db = await _fixture();
    addTearDown(db.close);
    final repo = AccountRepository.forMemoryFixture(db);
    await repo.upsertAccount(_account('a', 'Old', 20));
    final beforeAccounts = await db.query('accounts');
    final beforeEvents = await _events(db);
    await db.execute("""
      CREATE TRIGGER fixture_abort_new BEFORE INSERT ON account_events
      WHEN NEW.id = 'initial-b' BEGIN SELECT RAISE(ABORT, 'fixture abort'); END
    """);
    await expectLater(repo.upsertAccount(_account('b', 'Other', 70)),
        throwsA(isA<DatabaseException>()));
    expect(await db.query('accounts'), beforeAccounts);
    expect(await _events(db), beforeEvents);
    await db.execute('DROP TRIGGER fixture_abort_new');
    await repo.upsertAccount(_account('b', 'Other', 70));
    expect(await db.query('accounts', where: 'id = ?', whereArgs: ['b']), hasLength(1));
    expect((await _events(db)).singleWhere((r) => r['id'] == 'initial-b')['amount'], 70);
  });
}