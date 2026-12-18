import {createHash} from 'node:crypto';
import {types} from 'node:util';

export const transactionRepositoryPin = Object.freeze({
  commit: 'd522738c42ad3e038a1daec11a30a884aa8c3158',
  path: 'lib/features/transaction/transaction_repository.dart',
  blob: '66ac0cd0e74edbd06825a500e37350342bfc498b',
});

const checks = {
  "canonical_database": [
    [
      "shared_production_database",
      "ProductionDatabaseCoordinator.instance.database;"
    ],
    [
      "test_database_provider",
      "TransactionRepository.forTesting(Database database)"
    ]
  ],
  "ordinary_write": [
    [
      "schema_before_routing",
      "    await _ensureTransactionCurrencyColumns(db);\n    await _ensureRepaymentGroupColumn(db);\n\n    // Resolve routing"
    ],
    [
      "route_sqlite_snapshot",
      "final debitCard = await db.transaction<AccountRecord?>((txn) async {"
    ],
    [
      "ordinary_write_after_debit_exit",
      "if (candidate != null) return candidate;\n      await _requireUnambiguousTransactionLabels(txn, record);\n      await txn.insert("
    ],
    [
      "ordinary_conflict_semantics",
      "conflictAlgorithm: ConflictAlgorithm.replace,"
    ]
  ],
  "currency_compatibility": [
    [
      "currency_default",
      "ALTER TABLE transactions ADD COLUMN currency_code TEXT NOT NULL DEFAULT 'TWD'"
    ],
    [
      "rate_default",
      "ALTER TABLE transactions ADD COLUMN exchange_rate_to_base REAL NOT NULL DEFAULT 1"
    ],
    [
      "base_amount_default",
      "ALTER TABLE transactions ADD COLUMN base_amount REAL NOT NULL DEFAULT 0"
    ]
  ],
  "repayment_compatibility": [
    [
      "repayment_group_column",
      "ALTER TABLE transactions ADD COLUMN repayment_group_id TEXT"
    ],
    [
      "repayment_group_index",
      "CREATE INDEX IF NOT EXISTS idx_transactions_repayment_group"
    ],
    [
      "explicit_group_bind",
      "whereArgs: [repaymentGroupId],"
    ],
    [
      "legacy_note_period_fallback",
      "final period = _periodFromNote(record.note);"
    ]
  ],
  "debit_boundary": [
    [
      "changed_debit_identity_holds",
      "candidate?.id != expectedDebitAccountId"
    ],
    [
      "service_after_route_transaction",
      "});\n    if (debitCard != null) {\n      final service = DebitCardPurchaseAuthorizationService("
    ],
    [
      "same_database_provider",
      "databaseProvider: () async => db,"
    ],
    [
      "authorization_request",
      "final receipt = await service.authorize("
    ],
    [
      "reviewed_replay_hold",
      "if (rejectDebitReplay && receipt.replayed) {"
    ]
  ],
  "additional_boundaries": [
    [
      "update_identity_and_mutability",
      "Future<int> updateRecord() => db.transaction((txn) async {\n      await _requireMutableTransaction(txn, record.id);\n      await _requireUnambiguousTransactionLabels(txn, record);"
    ],
    [
      "delete_mutability_before_id_write",
      "final db = await database;\n    await _requireMutableTransaction(db, id);"
    ],
    [
      "no_ddl_identity_query",
      "// Query the canonical primary key directly; no recent-row window or schema\n  // mutation is needed to check whether an already-confirmed ID exists."
    ]
  ]
};

// Crosswalk for static compatibility review only. This does not locate or
// deploy a Shadow Reader, authorize migration, or run the Dart/SQLite code.
export function buildTransactionCompatibility({commit, path, blob, bytes}) {
  const pin = transactionRepositoryPin;
  if (commit !== pin.commit || path !== pin.path || blob !== pin.blob) {
    throw new Error('TRANSACTION_COMPATIBILITY_LOCATOR_HOLD');
  }
  if (!Buffer.isBuffer(bytes) || bytes.length === 0 || bytes.length > 65536) {
    throw new Error('TRANSACTION_COMPATIBILITY_BYTES_HOLD');
  }
  // Preflight accepts ordinary bytes only. Shared memory is not an immutable
  // evidence envelope; a caller may instead supply a bounded readback copy.
  if (types.isSharedArrayBuffer(bytes.buffer)) {
    throw new Error('TRANSACTION_COMPATIBILITY_BYTES_HOLD');
  }
  const snapshot = Buffer.from(bytes);
  const id = createHash('sha1')
    .update('blob ' + snapshot.length + '\0').update(snapshot).digest('hex');
  if (id !== pin.blob) throw new Error('TRANSACTION_COMPATIBILITY_BLOB_HOLD');
  const source = new TextDecoder('utf-8', {fatal: true}).decode(snapshot);
  const groups = Object.fromEntries(Object.entries(checks).map(([group, entries]) => [
    group, entries.map(([key, anchor]) => {
      const start = source.indexOf(anchor);
      if (start < 0 || source.indexOf(anchor, start + 1) >= 0) {
        throw new Error('TRANSACTION_COMPATIBILITY_ANCHOR_HOLD:' + key);
      }
      const firstLine = source.slice(0, start).split('\n').length;
      const lastLine = firstLine + anchor.split('\n').length - 1;
      return {key, firstLine, lastLine};
    }),
  ]));
  return {
    state: 'CANDIDATE_ONLY',
    evidence: 'EXACT_SOURCE_STATIC',
    authorityChanged: false,
    runtime: 'NOT_RUN',
    source: {...pin},
    groups,
  };
}
