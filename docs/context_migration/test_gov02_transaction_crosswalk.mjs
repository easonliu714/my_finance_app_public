import {execFileSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {transactionRepositoryPin as pin, buildTransactionCompatibility as build}
  from './gov02_transaction_crosswalk.mjs';

function exactSource() {
  // An optional independently retrieved byte-for-byte fixture is still
  // authenticated by build's hard-coded blob; the normal path is offline Git.
  if (process.env.GOV02_TRANSACTION_FIXTURE) {
    return readFileSync(process.env.GOV02_TRANSACTION_FIXTURE);
  }
  return execFileSync('git', [
    '--no-replace-objects', 'cat-file', 'blob', pin.commit + ':' + pin.path,
  ], {env: {...process.env, GIT_NO_LAZY_FETCH: '1'}, maxBuffer: 65536});
}

test('exact source maps six groups with precise line ranges, no authority', () => {
  const bytes = exactSource();
  const lines = bytes.toString('utf8').split('\n');
  const evidence = build({...pin, bytes});
  assert.equal(evidence.state, 'CANDIDATE_ONLY');
  assert.equal(evidence.evidence, 'EXACT_SOURCE_STATIC');
  assert.equal(evidence.authorityChanged, false);
  assert.equal(evidence.runtime, 'NOT_RUN');
  assert.deepEqual(evidence.source, pin);
  assert.deepEqual(Object.keys(evidence.groups), [
    'canonical_database', 'ordinary_write', 'currency_compatibility',
    'repayment_compatibility', 'debit_boundary', 'additional_boundaries',
  ]);
  const range = (group, key) => {
    const result = evidence.groups[group].find(e => e.key === key);
    assert.ok(result);
    return lines.slice(result.firstLine - 1, result.lastLine).join('\n');
  };
  assert.match(range('canonical_database', 'shared_production_database'), /ProductionDatabaseCoordinator\.instance\.database/);
  assert.match(range('ordinary_write', 'ordinary_write_after_debit_exit'), /return candidate;\n[^]*await txn\.insert/);
  assert.match(range('currency_compatibility', 'rate_default'), /exchange_rate_to_base REAL NOT NULL DEFAULT 1/);
  assert.match(range('repayment_compatibility', 'repayment_group_index'), /idx_transactions_repayment_group/);
  assert.match(range('debit_boundary', 'service_after_route_transaction'), /\}\);\n    if \(debitCard != null\)/);
  assert.match(range('debit_boundary', 'same_database_provider'), /databaseProvider: \(\) async => db/);
  assert.match(range('additional_boundaries', 'update_identity_and_mutability'), /_requireMutableTransaction/);
});

test('ref, path, or blob drift holds before source bytes are needed', () => {
  for (const [key, value] of [
    ['commit', 'a8f1ad67'], ['path', 'lib/features/transaction/other.dart'],
    ['blob', '0000000000000000000000000000000000000000'],
  ]) {
    assert.throws(() => build({...pin, [key]: value}), /LOCATOR_HOLD/);
  }
});

test('forged exact metadata with one changed source byte holds', () => {
  const bytes = Buffer.from(exactSource());
  bytes[bytes.length - 1] ^= 1;
  assert.throws(() => build({...pin, bytes}), /BLOB_HOLD/);
});

test('reject absent, non-byte, and oversized inputs', () => {
  for (const bytes of [undefined, '', Buffer.alloc(0), Buffer.alloc(65537)]) {
    assert.throws(() => build({...pin, bytes}), /BYTES_HOLD/);
  }
});

test('shared memory is not an immutable transaction evidence envelope', () => {
  const raw = exactSource();
  const shared = Buffer.from(new SharedArrayBuffer(raw.length));
  raw.copy(shared);
  assert.deepEqual(shared, raw);
  assert.throws(() => build({...pin, bytes: shared}), /BYTES_HOLD/);
  const owned = Buffer.from(shared);
  assert.deepEqual(build({...pin, bytes: owned}), build({...pin, bytes: raw}));
});
