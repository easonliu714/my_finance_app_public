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

test('out-of-scope path is rejected before any transport read',async()=>{
  const outside='docs/unrelated.md';
  const reads=[];
  const args=fixture({
    readHead:async()=>{reads.push('head');return ref;},
    readTree:async()=>({sha:treeSha,truncated:false,tree:[{path:outside,sha:blob,mode:'100644',type:'blob',size:raw.length}]}),
    readBlob:async()=>{reads.push('blob');return content;},
  });
  await assert.rejects(readLiveCandidate({...args,path:outside}),/INVALID_SOURCE_ID/);
  assert.deepEqual(reads,[]);
});
test('absent, stale, duplicate, or wrong-blob locators cannot read a file body',async()=>{
  for (const locators of [
    [],
    [{sources:[{...shards[0].sources[0],ref:'c'.repeat(40)}]}],
    [...shards,...shards],
    [{sources:[{...shards[0].sources[0],blob:'d'.repeat(40)}]}],
  ]) {
    let reads=0;
    await assert.rejects(readLiveCandidate({...fixture({readBlob:async()=>{reads++;return content;}}),shards:locators}),/LOCATOR_ID_MISMATCH/);
    assert.equal(reads,0);
  }
});
test('a duplicate canonical tree path cannot read any file body',async()=>{
  let reads=0;
  const entry={path,sha:blob,mode:'100644',type:'blob',size:raw.length};
  await assert.rejects(readLiveCandidate(fixture({
    readTree:async()=>({sha:treeSha,truncated:false,tree:[entry,entry]}),
    readBlob:async()=>{reads++;return content;},
  })),/TREE_PATH_MISMATCH/);
  assert.equal(reads,0);
});
test('validated canonical read still reads one body and stays candidate-only',async()=>{
  let reads=0;
  const result=await readLiveCandidate(fixture({readBlob:async()=>{reads++;return content;}}));
  assert.equal(reads,1);
  assert.equal(result.authority,'CANDIDATE_ONLY');
});
