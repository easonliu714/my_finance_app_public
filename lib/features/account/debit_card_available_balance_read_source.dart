import 'package:sqflite/sqflite.dart';

import '../transaction/debit_card_settlement.dart';
import '../transaction/transaction_record.dart';
import 'account_event_record.dart';
import 'account_record.dart';
import 'account_repository.dart';
import 'debit_card_account_profile.dart';
import 'debit_card_repository.dart';

abstract interface class DebitCardAvailableBalanceReadSource {
  Future<List<AccountRecord>> listAccounts({bool includeArchived = false});

  Future<DebitCardAccountProfile?> getDebitCardProfile(String accountId);

  Future<List<AccountEventRecord>> listAccountEvents(String accountName);

  Future<List<TransactionRecord>> listAccountTransactions(String accountName);

  Future<List<DebitCardPendingSettlement>> listPendingDebitCardSettlements();
}

/// Canonical source capability for stable account-event ownership.
/// Legacy read sources retain their existing name-based interface.
abstract interface class StableDebitCardAccountEventReadSource
    implements DebitCardAvailableBalanceReadSource {
  Future<List<AccountEventRecord>> listAccountEventsById(String accountId);
}

abstract interface class DebitCardSnapshotReadSource
    implements DebitCardAvailableBalanceReadSource {
  Future<T> withDebitCardSnapshot<T>(
    Future<T> Function(DebitCardAvailableBalanceReadSource) read,
  );
}

class AccountRepositoryDebitCardAvailableBalanceReadSource
    implements StableDebitCardAccountEventReadSource, DebitCardSnapshotReadSource {
  const AccountRepositoryDebitCardAvailableBalanceReadSource(this.repository);

  final AccountRepository repository;

  @override
  Future<T> withDebitCardSnapshot<T>(
    Future<T> Function(DebitCardAvailableBalanceReadSource) read,
  ) async {
    final db = await repository.database;
    return db.transaction((txn) => read(_DebitCardTransactionReadSource(txn)));
  }

  @override
  Future<List<AccountRecord>> listAccounts({
    bool includeArchived = false,
  }) {
    return repository.listAccounts(includeArchived: includeArchived);
  }

  @override
  Future<DebitCardAccountProfile?> getDebitCardProfile(String accountId) {
    return repository.getDebitCardProfile(accountId);
  }

  @override
  Future<List<AccountEventRecord>> listAccountEvents(String accountName) {
    return repository.listAccountEvents(accountName);
  }

  @override
  Future<List<AccountEventRecord>> listAccountEventsById(String accountId) async {
    final db = await repository.database;
    return _DebitCardTransactionReadSource(db).listAccountEventsById(accountId);
  }

  @override
  Future<List<TransactionRecord>> listAccountTransactions(
    String accountName,
  ) {
    return repository.listAccountTransactions(accountName);
  }

  @override
  Future<List<DebitCardPendingSettlement>>
      listPendingDebitCardSettlements() async {
    final db = await repository.database;
    return DebitCardRepository(db).listSettlements(
      status: DebitCardSettlementStatus.pending,
    );
  }
}

/// Private, transaction-scoped query adapter. No repository calls, schema
/// preparation, or writes are allowed while this executor is bound.
class _DebitCardTransactionReadSource
    implements StableDebitCardAccountEventReadSource {
  const _DebitCardTransactionReadSource(this.txn);

  final DatabaseExecutor txn;

  @override
  Future<List<AccountRecord>> listAccounts({
    bool includeArchived = false,
  }) async {
    final rows = await txn.query(
      'accounts',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'is_archived ASC, sort_order ASC, name ASC, suffix ASC',
    );
    return rows.map(AccountRecord.fromMap).toList();
  }

  @override
  Future<DebitCardAccountProfile?> getDebitCardProfile(String accountId) =>
      DebitCardRepository(txn).getProfile(accountId);

  @override
  Future<List<AccountEventRecord>> listAccountEvents(String accountName) async {
    final rows = await txn.query(
      'account_events',
      where: 'account_name = ?',
      whereArgs: [accountName],
      orderBy: 'occurred_at ASC, created_at ASC',
    );
    return rows.map(AccountEventRecord.fromMap).toList();
  }

  @override
  Future<List<AccountEventRecord>> listAccountEventsById(String accountId) async {
    if (accountId.trim().isEmpty) return const <AccountEventRecord>[];
    final rows = await txn.query(
      'account_events',
      where: 'account_id = ?',
      whereArgs: [accountId],
      orderBy: 'occurred_at ASC, created_at ASC',
    );
    return rows.map(AccountEventRecord.fromMap).toList();
  }

  @override
  Future<List<TransactionRecord>> listAccountTransactions(
    String accountName,
  ) async {
    final rows = await txn.query(
      'transactions',
      where: 'account_name = ? OR from_account_name = ? '
          'OR to_account_name = ?',
      whereArgs: [accountName, accountName, accountName],
      orderBy: 'occurred_at ASC, created_at ASC',
    );
    return rows.map(TransactionRecord.fromMap).toList();
  }

  @override
  Future<List<DebitCardPendingSettlement>> listPendingDebitCardSettlements() =>
      DebitCardRepository(txn).listSettlements(
        status: DebitCardSettlementStatus.pending,
      );
}

