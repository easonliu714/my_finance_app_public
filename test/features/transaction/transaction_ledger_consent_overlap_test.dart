import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/features/transaction/transaction_ledger_refresh_signal.dart';

void main() {
  test('overlapping correction and failed restore invalidate every old consent',
      () async {
    final signal = TransactionLedgerRefreshSignal.instance;
    final before = signal.consentGeneration;
    expect(signal.isConsentCurrent(before), isTrue);
    final correction = Completer<void>();
    final restore = Completer<void>();
    final first = signal.withConsentInvalidatingMutation(() => correction.future);
    final duringCorrection = signal.consentGeneration;
    final second = signal.withConsentInvalidatingMutation(() => restore.future);
    final duringBoth = signal.consentGeneration;
    final failure = expectLater(second, throwsStateError);
    expect(signal.isConsentCurrent(before), isFalse);
    expect(signal.isConsentCurrent(duringCorrection), isFalse);
    expect(signal.isConsentCurrent(duringBoth), isFalse);
    correction.complete();
    await first;
    final duringRestore = signal.consentGeneration;
    expect(signal.isConsentCurrent(duringRestore), isFalse);
    restore.completeError(StateError('synthetic restore rollback'));
    await failure;
    expect(signal.isConsentCurrent(duringRestore), isFalse);
    expect(signal.isConsentCurrent(duringBoth), isFalse);
    expect(signal.isConsentCurrent(before), isFalse);
    expect(signal.isConsentCurrent(signal.consentGeneration), isTrue);
  });
}
