import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/features/transaction/reviewed_voice_save_fence.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const first = 'voice-00000000-0000-4000-8000-000000000001';
const second = 'voice-00000000-0000-4000-8000-000000000002';

void main() {
  setUpAll(sqfliteFfiInit);

  test('durable submitting receipt survives cold reopen; exact ledger absence holds', () async {
    final root = await Directory.systemTemp.createTemp('voice-receipt-fixture');
    addTearDown(() => root.delete(recursive: true));
    final path = '${root.path}/fence.db';
    final ledger = await databaseFactoryFfi.openDatabase('${root.path}/formal.db');
    addTearDown(ledger.close);
    await ledger.execute('CREATE TABLE transactions (id TEXT PRIMARY KEY)');
    var side = await databaseFactoryFfi.openDatabase(path);
    await side.execute(SqliteReviewedVoiceSaveFence.schema);
    await side.execute(SqliteReviewedVoiceSaveFence.spentSchema);
    var port = SqliteReviewedVoiceSaveFence.forTesting(() async => side, () async => ledger);
    expect(await port.reserve(first, 10), isTrue);
    expect(await port.reserve(second, 11), isTrue); // never submitted: may be replaced
    expect(await port.claim(first, 10), isNull);
    expect(await port.claim(second, 10), isNull);
        final unstarted = (await port.claim(second, 11))!;
    await unstarted.cancelBeforeWriter();
    expect(await port.reserve(second, 11), isTrue);
    final started = (await port.claim(second, 11))!;
    started.markWriterInvoked();
    await started.cancelBeforeWriter(); // must not erase a possible write

    await side.close();
    side = await databaseFactoryFfi.openDatabase(path);
    addTearDown(side.close);
    port = SqliteReviewedVoiceSaveFence.forTesting(() async => side, () async => ledger);

    expect((await port.inspect()).state, VoiceReceiptState.unresolved);
    expect(await port.reserve(first, 12), isFalse);
    expect(await port.claim(second, 11), isNull);
    expect(await port.acknowledgeRecorded(second), isFalse);
    await ledger.insert('transactions', {'id': first});
    expect((await port.inspect()).state, VoiceReceiptState.unresolved);
    await ledger.insert('transactions', {'id': second});
    final observed = await port.inspect();
    expect(observed.state, VoiceReceiptState.saved);
    expect(observed.draftId, second);
    expect(await port.acknowledgeRecorded(first), isFalse); // stale dialog id
    await ledger.delete('transactions', where: 'id = ?', whereArgs: [second]);
    expect(await port.acknowledgeRecorded(second), isFalse); // older restore
    expect((await port.inspect()).state, VoiceReceiptState.unresolved);
    await ledger.insert('transactions', {'id': second});
    expect(await port.acknowledgeRecorded(second), isTrue);
    expect(await ledger.query('transactions'), hasLength(2)); // acknowledgement is read-only
    expect(await port.reserve(second, 12), isFalse); // spent after acknowledgment
    expect(await port.reserve(first, 12), isTrue);
  });
}
