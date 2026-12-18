import {execFileSync} from 'node:child_process';
import {pathToFileURL} from 'node:url';
import {createHash} from 'node:crypto';
import {buildTransactionCompatibility, transactionRepositoryPin} from './gov02_transaction_crosswalk.mjs';

export const reviewedTransactionRef = transactionRepositoryPin.commit;
export const reviewedTransactionInputs = Object.freeze([
  {
    "path": "lib/features/transaction/transaction_entry_page.dart",
    "blob": "6948586b7f60debbf2176c8fb261b119b82c3f2b"
  },
  {
    "path": "lib/features/transaction/transaction_providers.dart",
    "blob": "a8bc5a816bc819488e7cebd9ee8d04077ad44d35"
  },
  {
    "path": "lib/features/transaction/auto_top_up_transaction_store.dart",
    "blob": "ac86a4f9c2ef010cecb364069eb96004edf33bb2"
  },
  {
    "path": "lib/features/account/stored_value_auto_top_up_service.dart",
    "blob": "5830ca933833ae838788455a19df59b874a4f0c3"
  },
  {
    "path": "lib/features/transaction/debit_card_purchase_authorization_service.dart",
    "blob": "6d6f63fd979419a4025a5f7d4e478afd7651e5cb"
  },
  {
    "path": "lib/database/production_database_coordinator.dart",
    "blob": "ee0d7e385798c998700f28cca1495cb34332cb07"
  },
  {
    "path": "lib/features/transaction/transaction_repository.dart",
    "blob": "66ac0cd0e74edbd06825a500e37350342bfc498b"
  },
  {
    "path": "lib/database/production_schema_v17.dart",
    "blob": "2c1ce67bc63e877d7aff2969bbded57aa44222ad"
  },
  {
    "path": "lib/database/production_schema_v18.dart",
    "blob": "a885dce0558e02972d09e615d1e5493921ecffcf"
  },
  {
    "path": "lib/database/production_schema_v20_wallet_top_up_tables.dart",
    "blob": "cd549ec6321aec658b84f534f382fd82bbcf5430"
  },
  {
    "path": "lib/database/production_schema_v21_wallet_top_up_execution.dart",
    "blob": "ff858f4b7189181275893dd85a50ffa7d5edba31"
  },
  {
    "path": "lib/features/account/account_repository.dart",
    "blob": "12d27590e2dd1403c7822407217652f153bb7181"
  }
]
  .map(row=>Object.freeze(row)));
const groups = [
  [
    "review_entry",
    0,
    "claim.markWriterInvoked();",
    "await canonicalWriter.addReviewedExpense(record, expectedAccountId: reviewedId);"
  ],
  [
    "provider_bridge",
    1,
    "return AutoTopUpTransactionStore.instance;",
    "await store.insertReviewedExpense("
  ],
  [
    "reviewed_routing",
    2,
    "record, expectedAccountId: expectedAccountId, rejectReplay: true,",
    "record, expectedPaymentAccountId: expectedAccountId,"
  ],
  [
    "stored_value_transaction",
    3,
    "return database.transaction((txn) async {",
    "transfer.toMap(),",
    "outcome: WalletTopUpExecutionOutcome.posted,"
  ],
  [
    "debit_authorization_transaction",
    4,
    "return db.transaction((txn) async {",
    "request.transaction.toMap(),",
    "settlement.toMap(),",
    "audit.toMap(),"
  ],
  [
    "shared_db_coordinator",
    5,
    "Future<Database> get database => AccountRepository.instance.database;"
  ],
  [
    "repository_debit_handoff",
    6,
    "if (candidate != null) return candidate;",
    "});\n    if (debitCard != null) {",
    "databaseProvider: () async => db,"
  ],
  [
    "debit_settlement_schema",
    7,
    "CREATE TABLE IF NOT EXISTS debit_card_settlements (",
    "transaction_id TEXT NOT NULL UNIQUE,"
  ],
  [
    "debit_audit_schema",
    8,
    "CREATE TABLE IF NOT EXISTS debit_card_authorization_audits (",
    "REFERENCES debit_card_settlements(id) ON DELETE RESTRICT"
  ],
  [
    "wallet_profile_and_audit_schema",
    9,
    "CREATE TABLE IF NOT EXISTS wallet_top_up_profiles (",
    "CREATE TABLE IF NOT EXISTS wallet_top_up_audits ("
  ],
  [
    "wallet_execution_schema",
    10,
    "CREATE TABLE IF NOT EXISTS wallet_top_up_executions ("
  ],
  [
    "physical_ledger_schema",
    11,
    "CREATE TABLE IF NOT EXISTS transactions (",
    "repayment_group_id TEXT,",
    "CREATE TABLE IF NOT EXISTS accounts ("
  ]
];
const decoder = new TextDecoder('utf-8',{fatal:true});

// Immutable caller-supplied evidence only: no adapter, disk or network calls.
// Do not return a partial graph or infer runtime or governance authority.
export function buildReviewedTransactionFlow(input) {
  if (!Array.isArray(input) || input.length!==reviewedTransactionInputs.length) {
    throw Error('REVIEW_FLOW_COVERAGE_HOLD');
  }
  const sources=new Map();
  let aggregate=0;
  for (const item of input) {
    if (!item || typeof item!=='object') throw Error('REVIEW_FLOW_LOCATOR_HOLD');
    const {ref,path,blob,bytes}=item;
    const pin=reviewedTransactionInputs.find(x=>x.path===path);
    if (!pin || ref!==reviewedTransactionRef || blob!==pin.blob || sources.has(path)) {
      throw Error('REVIEW_FLOW_LOCATOR_HOLD');
    }
    if (!Buffer.isBuffer(bytes) || bytes.length===0 || bytes.length>65536 ||
        (aggregate+=bytes.length)>262144) throw Error('REVIEW_FLOW_BYTES_HOLD');
    const snapshot=Buffer.from(bytes);
    const digest=createHash('sha1').update('blob '+snapshot.length+'\0')
      .update(snapshot).digest('hex');
    if(digest!==blob) throw Error('REVIEW_FLOW_BLOB_HOLD');
    sources.set(path,snapshot);
  }
  const boundaries=Object.fromEntries(groups.map(([key,index,...anchors])=>{
    const pin=reviewedTransactionInputs[index];
    const text=decoder.decode(sources.get(pin.path));
    const regions=anchors.map(anchor=>{
      const at=text.indexOf(anchor);
      if(at<0 || text.indexOf(anchor,at+1)>=0) throw Error('REVIEW_FLOW_ANCHOR_HOLD');
      const from=text.slice(0,at).split('\n').length;
      return {from,to:from+anchor.split('\n').length-1};
    });
    return [key,{...pin,regions}];
  }));
  const repo=buildTransactionCompatibility({...transactionRepositoryPin,
    bytes:sources.get(transactionRepositoryPin.path)});
  return {
    state:'CANDIDATE_ONLY', evidence:'EXACT_SOURCE_STATIC', ref:reviewedTransactionRef,
    runtime:'NOT_RUN', authorityChanged:false, boundaries, compatibility:repo.groups,
    routes:[
      {kind:'ordinary_or_stored_value',
        boundaries:['review_entry','provider_bridge','reviewed_routing','stored_value_transaction'],
        schema:['shared_db_coordinator','physical_ledger_schema','wallet_profile_and_audit_schema','wallet_execution_schema']},
      {kind:'debit',
        boundaries:['review_entry','provider_bridge','reviewed_routing','repository_debit_handoff','debit_authorization_transaction'],
        schema:['shared_db_coordinator','physical_ledger_schema','debit_settlement_schema','debit_audit_schema']},
    ],
  };
}

export function readReviewedTransactionFlowFromLocalGit(checkout) {
  const rows=reviewedTransactionInputs.map(pin=>{
    let bytes;
    try {
      bytes=execFileSync('git',['--no-replace-objects','cat-file','blob',
        reviewedTransactionRef+':'+pin.path],{
        cwd:checkout,timeout:10000,maxBuffer:65536,
        env:{...process.env,GIT_NO_LAZY_FETCH:'1',GIT_ALLOW_PROTOCOL:'',GIT_TERMINAL_PROMPT:'0'},
        stdio:['ignore','pipe','ignore'],
      });
    } catch {
      throw Error('REVIEW_FLOW_GIT_INPUT_UNAVAILABLE');
    }
    return {...pin,ref:reviewedTransactionRef,bytes};
  });
  return buildReviewedTransactionFlow(rows);
}

if (process.argv[1] && import.meta.url===pathToFileURL(process.argv[1]).href) {
  try {
    console.log(JSON.stringify(readReviewedTransactionFlowFromLocalGit(process.argv[2])));
  } catch (error) {
    console.error(error.message);
    process.exitCode=1;
  }
}
