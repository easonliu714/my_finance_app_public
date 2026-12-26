import 'dart:async';

class TransactionLedgerRefreshSignal {
  TransactionLedgerRefreshSignal._();

  static final TransactionLedgerRefreshSignal instance =
      TransactionLedgerRefreshSignal._();

  final StreamController<void> _controller = StreamController<void>.broadcast(
    sync: true,
  );

  Stream<void> get stream => _controller.stream;

  // In-isolate consent lifetime, NOT a persisted posting/tombstone authority.
  // A destructive restore or award correction invalidates an open modal.
  int _consentGeneration = 0;
  int _activeConsentInvalidations = 0;

  int get consentGeneration => _consentGeneration;

  bool isConsentCurrent(int generation) =>
      _activeConsentInvalidations == 0 && generation == _consentGeneration;

  Future<T> withConsentInvalidatingMutation<T>(
      Future<T> Function() operation) async {
    _consentGeneration++;
    _activeConsentInvalidations++;
    try {
      return await operation();
    } finally {
      _activeConsentInvalidations--;
      _consentGeneration++;
    }
  }

  void emit() => _controller.add(null);
}
