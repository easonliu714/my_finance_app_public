import {execFileSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readLiveCandidate, readLiveCandidateWithTransactionPreflight as readWithPreflight} from './gov02_reader_adapter.mjs';
import {transactionRepositoryPin as txPin} from './gov02_transaction_crosswalk.mjs';
import {shippedTransactionCandidateLocators as shipped} from './gov02_transaction_current_locators.mjs';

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

function exactTransactionFixture() {
  if (process.env.GOV02_TRANSACTION_FIXTURE) {
    return readFileSync(process.env.GOV02_TRANSACTION_FIXTURE);
  }
  return execFileSync('git', [
    '--no-replace-objects', 'cat-file', 'blob', txPin.commit + ':' + txPin.path,
  ], {env: {...process.env, GIT_NO_LAZY_FETCH: '1', GIT_ALLOW_PROTOCOL: ''}, maxBuffer: 65536});
}

function pairedFixture(log, heads=[txPin.commit, txPin.commit]) {
  const args = fixture();
  const inner = args.transport;
  return {...args, shards: [{sources: [{...shards[0].sources[0],ref:txPin.commit}]}],
    transport: {
      readHead: async () => { log.push('head'); return heads.shift(); },
      readCommit: async sha => { log.push('commit'); return {sha,tree:treeSha}; },
      readTree: async (...args) => { log.push('tree'); return inner.readTree(...args); },
      readBlob: async sha => { log.push(sha); return inner.readBlob(sha); },
    },
  };
}
test('paired mode returns one pinned snapshot with no additional blob fetch', async()=>{
  const log=[];
  const result=await readWithPreflight(pairedFixture(log), {...txPin, bytes:exactTransactionFixture()});
  assert.equal(result.authority,'CANDIDATE_ONLY');
  assert.equal(result.candidate.ref,txPin.commit);
  assert.equal(result.compatibility.source.commit,result.candidate.ref);
  assert.equal(result.compatibility.authorityChanged,false);
  assert.equal(result.compatibility.runtime,'NOT_RUN');
  assert.deepEqual(log,['head','commit','tree',blob,'head']);
});
test('missing or invalid paired evidence and forbidden paths read nothing', async()=>{
  for (const [evidence, message] of [
    [undefined,/TRANSACTION_PREFLIGHT_REQUIRED/],
    [{...txPin},/TRANSACTION_COMPATIBILITY_BYTES_HOLD/],
    [{...txPin, bytes:Buffer.from('forged')},/TRANSACTION_COMPATIBILITY_BLOB_HOLD/],
    [{...txPin, commit:'c'.repeat(40)},/TRANSACTION_COMPATIBILITY_LOCATOR_HOLD/],
  ]) {
    const log=[];
    await assert.rejects(readWithPreflight(pairedFixture(log),evidence),message);
    assert.deepEqual(log,[]);
  }
  const log=[];
  await assert.rejects(readWithPreflight({...pairedFixture(log),path:txPin.path},
    {...txPin,bytes:exactTransactionFixture()}),/INVALID_SOURCE_ID/);
  assert.deepEqual(log,[]);
});
test('paired mode rejects live-ref mismatch before commit, tree, or body', async()=>{
  const log=[];
  await assert.rejects(readWithPreflight(pairedFixture(log,['c'.repeat(40)]),
    {...txPin,bytes:exactTransactionFixture()}),/TRANSACTION_PREFLIGHT_REF_MISMATCH/);
  assert.deepEqual(log,['head']);
});
test('paired mode rejects drift without releasing combined evidence', async()=>{
  const log=[];
  await assert.rejects(readWithPreflight(pairedFixture(log,[txPin.commit,'c'.repeat(40)]),
    {...txPin,bytes:exactTransactionFixture()}),/HEAD_DRIFT/);
  assert.deepEqual(log,['head','commit','tree',blob,'head']);
});

const expectedShipped = [
  ['docs/PROJECT_ROADMAP_PR_ISSUE_CLOSURE_AUDIT.md','d8015d609d1199643a961260ac23275d70fc6df0',109061,45,11,17],
  ['docs/PROJECT_UI_API_DB_FEATURE_TREE.md','5fe7e577107455924b812b0eb5f46622196dec0b',1120227,367,1,7],
];

test('shipped candidate covers exactly the immutable A pair with independent copies',()=>{
  const first = shipped();
  assert.equal(first.length,1);
  assert.equal(first[0].sources.length,2);
  for (const [path, id, , count, start, end] of expectedShipped) {
    const matches = first[0].sources.filter(x=>x.ref===txPin.commit&&x.path===path);
    assert.equal(matches.length,1);
    const entry=matches[0];
    assert.equal(entry.blob,id);
    assert.equal(entry.sections.length,count);
    assert.deepEqual(entry.sections.filter(x=>x.classification==='CURRENT_LABEL')
      .map(x=>[x.start,x.end]),[[start,end]]);
  }
  first[0].sources[0].sections[0].heading='tampered local clone';
  assert.notEqual(shipped()[0].sources[0].sections[0].heading,'tampered local clone');
});

test('omitted paired locators admit only the two shipped blob pins to body verification',async()=>{
  for (const [path,id,size,,start] of expectedShipped) {
    for (const entryId of [id,'d'.repeat(40)]) {
      const log=[];
      const transport={
        readHead:async()=>{log.push('head');return txPin.commit;},
        readCommit:async sha=>({sha,tree:treeSha}),
        readTree:async()=>({sha:treeSha,truncated:false,tree:[{
          path,sha:entryId,type:'blob',mode:'100644',size,
        }]}),
        readBlob:async sha=>{log.push(sha);return 'deliberately wrong body';},
      };
      await assert.rejects(readWithPreflight({transport,path,start},
        {...txPin,bytes:exactTransactionFixture()}),
      entryId===id?/SOURCE_BYTES_MISMATCH/:/LOCATOR_ID_MISMATCH/);
      assert.deepEqual(log,entryId===id?['head',id]:['head']);
    }
  }
});

test('explicit empty or historic locators never fall through to shipped data',async()=>{
  for (const locators of [[],shards]) {
    const [path,id,size,,start]=expectedShipped[0];
    const log=[];
    const transport={
      readHead:async()=>txPin.commit,
      readCommit:async sha=>({sha,tree:treeSha}),
      readTree:async()=>({sha:treeSha,truncated:false,tree:[{path,sha:id,type:'blob',mode:'100644',size}]}),
      readBlob:async sha=>{log.push(sha);return 'unexpected';},
    };
    await assert.rejects(readWithPreflight({transport,path,start,shards:locators},
      {...txPin,bytes:exactTransactionFixture()}),/LOCATOR_ID_MISMATCH/);
    assert.deepEqual(log,[]);
  }
});

test('malformed controls are rejected before any transport in either mode',async()=>{
  const cases=[
    [{start:0},/UNKNOWN_HEADING/],[{start:1.5},/UNKNOWN_HEADING/],
    [{start:'1'},/UNKNOWN_HEADING/],[{start:Infinity},/UNKNOWN_HEADING/],
    [{maxBytes:0},/INVALID_BUDGET/],[{maxBytes:49153},/INVALID_BUDGET/],
    [{maxBytes:null},/INVALID_BUDGET/],
  ];
  const bytes=exactTransactionFixture();
  for (const [patch,message] of cases) {
    const seen=[];
    const base={...fixture({readHead:async()=>{seen.push('unnecessary');return ref;}}),...patch};
    await assert.rejects(readLiveCandidate(base),message);
    await assert.rejects(readWithPreflight(base,{...txPin,bytes}),message);
    assert.deepEqual(seen,[]);
  }
});
test('exact locator rejects absent or historical heading before body transfer',async()=>{
  for(const [start,message] of [[99,/UNKNOWN_HEADING/],[3,/NOT_LIVE_CURRENT/]]) {
    let reads=0;
    await assert.rejects(readLiveCandidate({...fixture({readBlob:async()=>{reads++;return content;}}),start}),message);
    assert.equal(reads,0);
  }
});
test('duplicate locator ranges refuse before body; plausible false range still fails exact downstream',async()=>{
  for(const [sections,message,expectedReads] of [
    [[...shards[0].sources[0].sections,shards[0].sources[0].sections[0]],/LOCATOR_RANGE_MISMATCH/,0],
    [[{...shards[0].sources[0].sections[0],end:1},shards[0].sources[0].sections[1]],/LOCATOR_RANGE_MISMATCH/,1],
  ]){
    let reads=0;
    const altered=[{sources:[{...shards[0].sources[0],sections}]}];
    await assert.rejects(readLiveCandidate({...fixture({readBlob:async()=>{reads++;return content;}}),shards:altered}),message);
    assert.equal(reads,expectedReads);
  }
});

test('valid canonical head/path/locator cannot request an oversized whole source',async()=>{
  let reads=0;
  const args=fixture({
    readTree:async()=>({sha:treeSha,truncated:false,tree:[{
      path,sha:blob,type:'blob',mode:'100644',size:2*1024*1024+1,
    }]}),
    readBlob:async()=>{reads++;return content;},
  });
  await assert.rejects(readLiveCandidate(args),/SOURCE_SIZE_BUDGET_EXCEEDED/);
  assert.equal(reads,0);
});
test('under-reported connector text and malformed UTF-16 fail safely',async()=>{
  for(const body of ['活動'.repeat(raw.length), '活'.repeat(Math.floor(raw.length/2)), '\ud800', '\udc00', undefined,
    {toString(){throw Error('UNEXPECTED_COERCION');}}]){
    let reads=0;
    const args=fixture({readBlob:async()=>{reads++;return body;}});
    await assert.rejects(readLiveCandidate(args),/SOURCE_BYTES_MISMATCH/);
    assert.equal(reads,1);
  }
});
test('exact whole-source size limit is accepted without changing 48 KiB section semantics',async()=>{
  const cap=2*1024*1024;
  const base='## CURRENT — 活動 🎟️\nactive\n## HISTORICAL — old\n';
  const full=base+'x'.repeat(cap-Buffer.byteLength(base));
  const packed=Buffer.from(full), sha=createHash('sha1').update('blob '+packed.length+'\0').update(packed).digest('hex');
  const all=[{sources:[{ref,path,blob:sha,sections:[
    {start:1,end:2,heading:'## CURRENT — 活動 🎟️',classification:'CURRENT_LABEL'},
    {start:3,end:4,heading:'## HISTORICAL — old',classification:'HISTORICAL_LABEL'}]}]}];
  const args=fixture({readTree:async()=>({sha:treeSha,truncated:false,tree:[{
    path,sha,type:'blob',mode:'100644',size:packed.length,
  }]}),readBlob:async()=>full});
  const read=await readLiveCandidate({...args,shards:all});
  assert.equal(read.text,'## CURRENT — 活動 🎟️\nactive');
  assert.equal(read.authority,'CANDIDATE_ONLY');
});

test('valid sub-heading byte budgets reject before reading either candidate mode',async()=>{
  const heading=shards[0].sources[0].sections[0].heading;
  assert.ok(Buffer.byteLength(heading)>heading.length);
  const below=Buffer.byteLength(heading)-1;
  let reads=0;
  const args=fixture({readBlob:async()=>{reads++;return content;}});
  await assert.rejects(readLiveCandidate({...args,maxBytes:below}),/SECTION_BUDGET_EXCEEDED/);
  const log=[];
  await assert.rejects(readWithPreflight({...pairedFixture(log),maxBytes:below},
    {...txPin,bytes:exactTransactionFixture()}),/SECTION_BUDGET_EXCEEDED/);
  assert.equal(reads,0);
  assert.deepEqual(log,['head','commit','tree']);
  // At the heading boundary its text alone fits, but the body still must be
  // checked. The reader must not truncate the final section or strip its LF.
  await assert.rejects(readLiveCandidate({...args,maxBytes:below+1}),/SECTION_BUDGET_EXCEEDED/);
  assert.equal(reads,1);
  const expected='## CURRENT — 測試\nactive';
  const result=await readLiveCandidate({...args,maxBytes:Buffer.byteLength(expected)});
  assert.equal(result.text,expected);
  assert.equal(result.authority,'CANDIDATE_ONLY');
  assert.equal(reads,2);
});
