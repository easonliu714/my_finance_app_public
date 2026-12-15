import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readLiveCandidate} from './gov02_reader_adapter.mjs';

const ref = 'a'.repeat(40), treeSha = 'b'.repeat(40);
const path = 'docs/PROJECT_ROADMAP_PR_ISSUE_CLOSURE_AUDIT.md';
const content = '## CURRENT — 測試\nactive\n## HISTORICAL — old\nold\n';
const raw = Buffer.from(content), blob = createHash('sha1').update(`blob ${raw.length}\0`).update(raw).digest('hex');
const shards = [{sources:[{ref,path,blob,sections:[{start:1,end:2,heading:'## CURRENT — 測試',classification:'CURRENT_LABEL'},{start:3,end:5,heading:'## HISTORICAL — old',classification:'HISTORICAL_LABEL'}]}]}];
function fixture(overrides={}) {
  return {shards,path,start:1,transport:{readHead:async()=>ref,readCommit:async()=>({sha:ref,tree:treeSha}),readTree:async()=>({sha:treeSha,truncated:false,tree:[{path,sha:blob,mode:'100644',type:'blob',size:raw.length}]}),readBlob:async()=>content,...overrides}};
}
test('actual ESM adapter imports core and returns scoped current', async()=>{
  const result = await readLiveCandidate(fixture());
  assert.equal(result.text,'## CURRENT — 測試\nactive');
  assert.equal(result.authority,'CANDIDATE_ONLY');
});
test('head drift refuses result', async()=>{
  let n=0;
  await assert.rejects(readLiveCandidate(fixture({readHead:async()=>n++===0?ref:'c'.repeat(40)})),/HEAD_DRIFT/);
});
test('wrong commit identity',async()=>assert.rejects(readLiveCandidate(fixture({readCommit:async()=>({sha:'c'.repeat(40),tree:treeSha})})),/COMMIT_MISMATCH/));
test('truncated tree',async()=>assert.rejects(readLiveCandidate(fixture({readTree:async()=>({sha:treeSha,truncated:true,tree:[]})})),/TREE_UNVERIFIED/));
test('missing path',async()=>assert.rejects(readLiveCandidate(fixture({readTree:async()=>({sha:treeSha,truncated:false,tree:[]})})),/TREE_PATH_MISMATCH/));
test('tampered blob',async()=>assert.rejects(readLiveCandidate(fixture({readBlob:async()=>content+'x'})),/SOURCE_BYTES_MISMATCH/));
test('historical cannot be read as live',async()=>assert.rejects(readLiveCandidate({...fixture(),start:3}),/NOT_LIVE_CURRENT/));
test('byte budget fails closed',async()=>assert.rejects(readLiveCandidate({...fixture(),maxBytes:1}),/SECTION_BUDGET_EXCEEDED/));
