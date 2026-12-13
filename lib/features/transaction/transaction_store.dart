import 'transaction_record.dart';

abstract class TransactionStore {
  Future<void> insert(TransactionRecord record);
  Future<void> update(TransactionRecord record);
  Future<void> deleteById(String id);
  Future<void> deleteByRepaymentGroupId(String repaymentGroupId);
  Future<void> deleteLoanRepaymentCluster(TransactionRecord record);
  Future<List<TransactionRecord>> listRecent({int limit = 50});
  Future<double> monthlyIncome(DateTime month);
  Future<double> monthlyExpense(DateTime month);
}

/// The reviewed identity already exists; no new transaction was written.
class ReviewedDraftAlreadyRecorded implements Exception {
  const ReviewedDraftAlreadyRecorded();
}

/// Capability for reviewed expense inserts: the expected payment identity must
/// reach the actual transactional writer, never a name-only fallback.
abstract class ReviewedPaymentTransactionStore implements TransactionStore {
  Future<void> insertReviewedExpense(
    TransactionRecord record, {
    required String expectedAccountId,
  });
}

/// Exact, bounded primary-key lookup for stores backed by the formal ledger.
abstract class ExactTransactionIdentityStore implements TransactionStore {
  Future<bool> containsTransactionId(String id);
}
