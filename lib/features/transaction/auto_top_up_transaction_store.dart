import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:sqflite/sqflite.dart';

import '../account/account_record.dart';
import '../account/stored_value_auto_top_up_service.dart';
import '../account/wallet_top_up_execution.dart';
import 'transaction_record.dart';
import 'transaction_repository.dart';
import 'transaction_store.dart';
import 'transaction_type.dart';

class AutoTopUpTransactionStore
    implements ReviewedPaymentTransactionStore, ExactTransactionIdentityStore {
  AutoTopUpTransactionStore._()
      : _base = TransactionRepository.instance;

  @visibleForTesting
  // The test caller creates the repository. Both routes share its DB.
  AutoTopUpTransactionStore.forTesting(TransactionRepository repository)
      : _base = repository;

  static final AutoTopUpTransactionStore instance =
      AutoTopUpTransactionStore._();

  final TransactionRepository _base;

  Future<Database> get _database => _base.database;

  @override
  Future<void> insert(TransactionRecord record) async {
    final db = await _database;
    final debitCard = await _findDebitCardExpenseAccount(db, record);
    if (debitCard != null) {
      await _base.insertDebitCardExpense(
        record, expectedAccountId: debitCard.id,
      );
      return;
    }
    await StoredValueAutoTopUpService(db).insertSourceTransaction(record);
  }

  @override
  Future<void> insertReviewedExpense(
    TransactionRecord record, {
    required String expectedAccountId,
  }) async {
    if (record.type != TransactionType.expense ||
        expectedAccountId.trim().isEmpty) {
      throw StateError('草稿付款帳戶身分已變更，未保存交易');
    }
    final db = await _database;
    final debitCard = await _findDebitCardExpenseAccount(db, record);
    if (debitCard != null) {
      // Preserve the reviewed identity through the existing debit route;
      // both the repository and authorization service recheck it.
      if (debitCard.id != expectedAccountId) {
        throw StateError('草稿付款帳戶身分已變更，未保存交易');
      }
      await _base.insertDebitCardExpense(
        record, expectedAccountId: expectedAccountId, rejectReplay: true,
      );
      return;
    }
    final result = await StoredValueAutoTopUpService(db).insertSourceTransaction(
      record, expectedPaymentAccountId: expectedAccountId,
    );
    // The atomic writer, not the earlier UI lookup, decides whether this
    // reviewed draft actually created a transaction.
    if (result.replayed) throw const ReviewedDraftAlreadyRecorded();
  }

  @override
  Future<void> update(TransactionRecord record) async {
    await _requireMutable(record.id);
    await _base.update(record);
  }

  @override
  Future<void> deleteById(String id) async {
    await _requireMutable(id);
    await _base.deleteById(id);
  }

  @override
  Future<void> deleteByRepaymentGroupId(String repaymentGroupId) {
    return _base.deleteByRepaymentGroupId(repaymentGroupId);
  }

  @override
  Future<void> deleteLoanRepaymentCluster(TransactionRecord record) {
    return _base.deleteLoanRepaymentCluster(record);
  }

  @override
  Future<bool> containsTransactionId(String id) =>
      _base.containsTransactionId(id);

  @override
  Future<List<TransactionRecord>> listRecent({int limit = 50}) {
    return _base.listRecent(limit: limit);
  }

  @override
  Future<double> monthlyIncome(DateTime month) {
    return _base.monthlyIncome(month);
  }

  @override
  Future<double> monthlyExpense(DateTime month) {
    return _base.monthlyExpense(month);
  }

  Future<void> _requireMutable(String transactionId) async {
    final db = await _database;
    if (!await _tableExists(db, 'wallet_top_up_executions')) return;
    final normalizedId = transactionId.trim();
    final rows = await db.query(
      'wallet_top_up_executions',
      columns: const <String>['source_transaction_id'],
      where:
          'source_transaction_id = ? OR generated_transfer_transaction_id = ?',
      whereArgs: <Object?>[normalizedId, normalizedId],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      throw const WalletTopUpExecutionMutationBlocked(
        'Rule-generated stored-value source and transfer transactions cannot be edited or deleted directly.',
      );
    }
  }

  Future<AccountRecord?> _findDebitCardExpenseAccount(
    DatabaseExecutor db,
    TransactionRecord record,
  ) async {
    if (record.type != TransactionType.expense ||
        !await _tableExists(db, 'accounts')) {
      return null;
    }
    final rows = await db.query(
      'accounts',
      where: 'type = ?',
      whereArgs: <Object?>[AccountType.debitCard.name],
    );
    for (final row in rows) {
      final account = AccountRecord.fromMap(row);
      if (account.displayName == record.accountName.trim()) return account;
    }
    return null;
  }

  Future<bool> _tableExists(
    DatabaseExecutor db,
    String tableName,
  ) async {
    final rows = await db.query(
      'sqlite_master',
      columns: const <String>['name'],
      where: 'type = ? AND name = ?',
      whereArgs: <Object?>['table', tableName],
      limit: 1,
    );
    return rows.isNotEmpty;
  }
}
