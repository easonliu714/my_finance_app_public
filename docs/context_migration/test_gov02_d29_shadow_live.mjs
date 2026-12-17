import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {createGov02Transport} from './gov02_connector_transport.mjs';
import {readLiveCandidate} from './gov02_reader_adapter.mjs';

// Exact public Git materialization. No requests, writes, secrets or cutover.
const data = name => readFileSync(new URL(name, import.meta.url));
const rawJson = name => JSON.parse(data(name));
const file = index => 'GOV_02_HEADING_LOCATORS' +
  ['', '_CONTINUATION', '_CONTINUATION_02', '_CONTINUATION_03'][index] + '.json';
const oldShards = [0,1,2].map(i => rawJson(file(i)));
const d29 = rawJson(file(3));
const all = [...oldShards,d29];
const ref = 'd522738c42ad3e038a1daec11a30a884aa8c3158';
const sha = data('../../snapshot/tree').toString().trim();
const entries = data('../../snapshot/docs-tree').toString().trim().split('\n').map(line => {
  const [metadata,path] = line.split('\t');
  const [mode,type,sha,size] = metadata.trim().split(/\s+/);
  return {mode,type,sha,path,size:Number(size)};
});
const blobs = new Map(entries.map(e => [e.sha, data('../../snapshot/' + e.path.split('/').at(-1))]));
const gitBlob = bytes => createHash('sha1')
  .update(`blob ${bytes.length}\0`).update(bytes).digest('hex');
function fixture({drift=false, mutateBytes=false}={}) {
  let headReads=0;
  return createGov02Transport({
    fetchJson: async path => {
      if (path==='/git/ref/heads/issue-13-invoice-award-official-data') {
        const next=drift && headReads++ > 0 ? 'f'.repeat(40) : ref;
        return {ref:'refs/heads/issue-13-invoice-award-official-data',object:{type:'commit',sha:next}};
      }
      if (path==='/git/commits/'+ref) return {sha:ref,tree:{sha}};
      if (path==='/git/trees/'+sha+'?recursive=1') return {sha,truncated:false,tree:entries};
      throw Error('UNEXPECTED_CANDIDATE_ROUTE');
    },
    fetchBlobText: async blob => {
      assert.equal(gitBlob(blobs.get(blob)),blob);
      return blobs.get(blob).toString('utf8')+(mutateBytes?'!':'');
    },
  });
}
function current(s) {return s.sections.find(x=>x.classification==='CURRENT_LABEL');}
test('predecessor blobs are identical and aggregate has no duplicate ref/path', () => {
  for (const [i,p] of d29.predecessor_shards.entries()) {
    assert.equal(gitBlob(data(file(i))),p.blob);
    assert.equal(oldShards[i].sources.length,p.source_groups);
  }
  const keys = all.flatMap(v=>v.sources).map(v=>[v.ref,v.path].join('\0'));
  assert.equal(new Set(keys).size,keys.length);
});
for(const s of d29.sources){
  const mark=current(s);
  const args={path:s.path,start:mark.start};
  test(s.path+' predecessor-only does not claim current newer HEAD',async()=>{
    await assert.rejects(readLiveCandidate({...args,shards:oldShards,transport:fixture()}),/LOCATOR_ID_MISMATCH/);
  });
  test(s.path+' standalone connector transport + adapter exactly reproduce current text',async()=>{
    const actual=await readLiveCandidate({...args,shards:all,transport:fixture()});
    const expected=blobs.get(s.blob).toString('utf8').split('\n').slice(mark.start-1,mark.end).join('\n');
    assert.equal(actual.text,expected);assert.equal(actual.ref,ref);assert.equal(actual.authority,'CANDIDATE_ONLY');
  });
  test(s.path+' rejects branch drift and wrong public blob',async()=>{
    await assert.rejects(readLiveCandidate({...args,shards:all,transport:fixture({drift:true})}),/HEAD_DRIFT/);
    await assert.rejects(readLiveCandidate({...args,shards:all,transport:fixture({mutateBytes:true})}),/SOURCE_BYTES_MISMATCH/);
  });
}
