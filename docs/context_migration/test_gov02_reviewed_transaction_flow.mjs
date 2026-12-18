import {test} from 'node:test';
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {readFileSync,mkdtempSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {
  buildReviewedTransactionFlow as build,
  readReviewedTransactionFlowFromLocalGit as fromGit,
  reviewedTransactionInputs as pins, reviewedTransactionRef as ref,
} from './gov02_reviewed_transaction_flow.mjs';

function fixture(){
  const root=process.env.GOV02_REVIEW_FLOW_FIXTURE;
  return pins.map(pin=>({...pin,ref,bytes:root ? readFileSync(join(root,pin.path)) :
    execFileSync('git',['--no-replace-objects','cat-file','blob',ref+':'+pin.path], {
      env:{...process.env,GIT_NO_LAZY_FETCH:'1',GIT_ALLOW_PROTOCOL:''},maxBuffer:65536,
    })}));
}
test('exact graph separates reviewed writer paths and assigns physical/aux DDL',()=>{
  const values=fixture();
  const result=build(values);
  assert.equal(result.state,'CANDIDATE_ONLY');
  assert.equal(result.runtime,'NOT_RUN');
  assert.equal(result.authorityChanged,false);
  assert.equal(Object.keys(result.boundaries).length,pins.length);
  const ordinary=result.routes.find(row=>row.kind==='ordinary_or_stored_value');
  const debit=result.routes.find(row=>row.kind==='debit');
  assert.deepEqual(ordinary.boundaries,['review_entry','provider_bridge','reviewed_routing','stored_value_transaction']);
  assert.deepEqual(debit.boundaries,['review_entry','provider_bridge','reviewed_routing','repository_debit_handoff','debit_authorization_transaction']);
  assert.ok(ordinary.schema.includes('wallet_execution_schema'));
  assert.ok(debit.schema.includes('debit_audit_schema'));
  assert.ok(result.compatibility.currency_compatibility.length);
  const contents=(key)=>{const row=result.boundaries[key];
    const lines=values.find(v=>v.path===row.path).bytes.toString('utf8').split('\n');
    return row.regions.map(({from,to})=>lines.slice(from-1,to).join('\n')).join('\n');};
  assert.match(contents('physical_ledger_schema'),/CREATE TABLE IF NOT EXISTS transactions/);
  assert.match(contents('stored_value_transaction'),/return database\.transaction[^]*transfer\.toMap/);
  assert.match(contents('debit_authorization_transaction'),/request\.transaction\.toMap[^]*settlement\.toMap[^]*audit\.toMap/);
  assert.match(contents('debit_audit_schema'),/REFERENCES debit_card_settlements/);
});
test('missing and duplicate coverage do not emit even the ordinary path',()=>{
  const a=fixture();
  assert.throws(()=>build(a.slice(0,-1)),/COVERAGE_HOLD/);
  assert.throws(()=>build([...a.slice(0,-1),a[0]]),/LOCATOR_HOLD/);
});
test('mixed references and forged bytes fail even for last DDL file',()=>{
  const a=fixture(), last=a.at(-1);
  assert.throws(()=>build([...a.slice(0,-1),{...last,ref:'f'.repeat(40)}]),/LOCATOR_HOLD/);
  const bytes=Buffer.from(last.bytes); bytes[bytes.length-1]^=1;
  assert.throws(()=>build([...a.slice(0,-1),{...last,bytes}]),/BLOB_HOLD/);
  assert.throws(()=>build([...a.slice(0,-1),{...last,bytes:Buffer.alloc(65537)}]),/BYTES_HOLD/);
});
test('normal offline checkout missing the pinned object holds',()=>{
  const empty=mkdtempSync(join(tmpdir(),'gov02-missing-checkout-'));
  try{ assert.throws(()=>fromGit(empty),/GIT_INPUT_UNAVAILABLE/); }
  finally{ rmSync(empty,{recursive:true,force:true}); }
});
