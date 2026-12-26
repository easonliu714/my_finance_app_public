import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import 'transaction_repository.dart';

/// Owns opaque reviewed-voice save identity only. Never stores a draft's
/// transcript, account, amount or review authority in this sidecar.
abstract class ReviewedVoiceSaveFence {
  Future<bool> reserve(String id, int observedGeneration);
  Future<ReviewedVoiceClaim?> claim(String id, int observedGeneration);
  Future<VoiceReceiptReadback> inspect();
  Future<bool> acknowledgeRecorded(String id);
}

enum VoiceReceiptState { none, saved, unresolved }

class VoiceReceiptReadback {
  const VoiceReceiptReadback(this.state, [this.draftId]);
  final VoiceReceiptState state;
  final String? draftId;
}

class ReviewedVoiceClaim {
  ReviewedVoiceClaim._(this._cancel);
  final Future<void> Function() _cancel;
  bool _closed = false;

  /// Only the caller that has not invoked the canonical writer may cancel.
  Future<void> cancelBeforeWriter() async {
    if (_closed) return;
    _closed = true;
    await _cancel();
  }

  void markWriterInvoked() => _closed = true;
}

class SqliteReviewedVoiceSaveFence implements ReviewedVoiceSaveFence {
  SqliteReviewedVoiceSaveFence.forTesting(this._sidecar, this._formalLedger);

  static final instance = SqliteReviewedVoiceSaveFence.forTesting(
    _openPrivate, () => TransactionRepository.instance.database,
  );

  final Future<Database> Function() _sidecar;
  final Future<Database> Function() _formalLedger;
  static Future<Database>? _database;

  static const schema = '''
    CREATE TABLE reviewed_voice_save (
      slot INTEGER PRIMARY KEY CHECK(slot = 1),
      draft_id TEXT NOT NULL,
      observed_generation INTEGER NOT NULL CHECK(observed_generation >= 0),
      phase TEXT NOT NULL CHECK(phase IN ('open', 'submitting')),
      claim_nonce TEXT,
      CHECK((phase = 'open' AND claim_nonce IS NULL) OR
            (phase = 'submitting' AND claim_nonce IS NOT NULL))
    )
  ''';
  static const maxSpentIds = 100000;
  static const spentSchema = '''
    CREATE TABLE reviewed_voice_spent (draft_id TEXT PRIMARY KEY NOT NULL)
  ''';
  static const insertSpent = '''
    INSERT INTO reviewed_voice_spent (draft_id) VALUES (?)
  ''';
  static const cancelUnstarted = '''
    DELETE FROM reviewed_voice_save
      WHERE slot = 1 AND draft_id = ? AND claim_nonce = ? AND phase = 'submitting'
  ''';
  static const clearUnstartedSpent = '''
    DELETE FROM reviewed_voice_spent WHERE draft_id = ?
  ''';
  static const insertOpen = '''
    INSERT OR IGNORE INTO reviewed_voice_save
      (slot, draft_id, observed_generation, phase) VALUES (1, ?, ?, 'open')
  ''';
  static const replaceOpen = '''
    UPDATE reviewed_voice_save SET draft_id = ?, observed_generation = ?
      WHERE slot = 1 AND phase = 'open'
  ''';
  static const claimOpen = '''
    UPDATE reviewed_voice_save SET phase = 'submitting', claim_nonce = ?
      WHERE slot = 1 AND draft_id = ? AND observed_generation = ? AND phase = 'open'
  ''';
  static const removeRecorded = '''
    DELETE FROM reviewed_voice_save
      WHERE slot = 1 AND draft_id = ? AND phase = 'submitting'
  ''';

  static Future<Database> _openPrivate() => _database ??= _create();
  static Future<Database> _create() async {
    final root = await getDatabasesPath();
    return openDatabase('$root/reviewed_voice_save_v1.db', version: 1,
        onConfigure: (db) async {
      await db.execute('PRAGMA synchronous = FULL');
    }, onCreate: (db, version) async {
      await db.execute(schema);
      await db.execute(spentSchema);
    });
  }

  static final _id = RegExp(r'^voice-[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$');

  @override
  Future<bool> reserve(String id, int observedGeneration) async {
    if (!_id.hasMatch(id) || observedGeneration < 0) return false;
    final db = await _sidecar();
    return db.transaction((txn) async {
      if (await _wasSpent(txn, id) || !await _hasCapacity(txn)) return false;
      // A fresh explicit draft can replace a previous never-submitted one.
      // The stale route loses its later claim CAS; submitting is never replaced.
      final replaced = await txn.rawUpdate(replaceOpen, [id, observedGeneration]);
      if (replaced == 1) return true;
      await txn.rawInsert(insertOpen, [id, observedGeneration]);
      final rows = await txn.query('reviewed_voice_save', where: 'slot = 1');
      return rows.length == 1 && rows.single['draft_id'] == id &&
          rows.single['observed_generation'] == observedGeneration &&
          rows.single['phase'] == 'open';
    }, exclusive: true);
  }

  Future<bool> _wasSpent(DatabaseExecutor db, String id) async =>
      (await db.query('reviewed_voice_spent', columns: const ['draft_id'],
        where: 'draft_id = ?', whereArgs: [id], limit: 1)).isNotEmpty;

  Future<bool> _hasCapacity(DatabaseExecutor db) async =>
      ((await db.rawQuery('SELECT count(*) AS n FROM reviewed_voice_spent'))
        .single['n']! as int) < maxSpentIds;

  @override
  Future<ReviewedVoiceClaim?> claim(String id, int observedGeneration) async {
    if (!_id.hasMatch(id) || observedGeneration < 0) return null;
    final db = await _sidecar();
    final nonce = const Uuid().v4();
    final admitted = await db.transaction((txn) async {
      if (await _wasSpent(txn, id) || !await _hasCapacity(txn)) return false;
      if (await txn.rawUpdate(claimOpen, [nonce, id, observedGeneration]) != 1) {
        return false;
      }
      await txn.rawInsert(insertSpent, [id]);
      return true;
    }, exclusive: true);
    if (!admitted) return null;
    return ReviewedVoiceClaim._(() async {
      await db.transaction((txn) async {
        if (await txn.rawDelete(cancelUnstarted, [id, nonce]) != 1) return;
        if (await txn.rawDelete(clearUnstartedSpent, [id]) != 1) {
          throw StateError('REVIEWED_VOICE_RECEIPT_CUSTODY_HOLD');
        }
      }, exclusive: true);
    });
  }

  Future<String?> _submittingId(DatabaseExecutor db) async {
    final rows = await db.query('reviewed_voice_save',
        columns: const ['draft_id'], where: "slot = 1 AND phase = 'submitting'");
    if (rows.isEmpty) return null;
    final id = rows.single['draft_id'];
    if (id is! String || !_id.hasMatch(id)) {
      throw StateError('REVIEWED_VOICE_RECEIPT_INVALID');
    }
    return id;
  }

  Future<bool> _recordExists(DatabaseExecutor db, String id) async =>
      (await db.query('transactions', columns: const ['id'],
          where: 'id = ?', whereArgs: [id], limit: 1)).isNotEmpty;

  @override
  Future<VoiceReceiptReadback> inspect() async {
    final id = await _submittingId(await _sidecar());
    if (id == null) return const VoiceReceiptReadback(VoiceReceiptState.none);
    final found = await _recordExists(await _formalLedger(), id);
    return VoiceReceiptReadback(
      found ? VoiceReceiptState.saved : VoiceReceiptState.unresolved, id,
    );
  }

  @override
  Future<bool> acknowledgeRecorded(String id) async {
    if (!_id.hasMatch(id)) return false;
    final formal = await _formalLedger();
    // Keep the authoritative row protected against a competing destructive
    // SQLite writer while deleting only the exact sidecar marker. No ledger DML.
    return formal.transaction((txn) async {
      if (!await _recordExists(txn, id)) return false;
      final sidecar = await _sidecar();
      return await sidecar.rawDelete(removeRecorded, [id]) == 1;
    }, exclusive: true);
  }
}
