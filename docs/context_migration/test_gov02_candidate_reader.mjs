import {bytes, sha1, openCandidateSource} from './gov02_candidate_reader.mjs';
// Exact-source fixture runner; caller supplies canonical bytes and verified tree metadata.
function runCandidateTests(input, liveRef){
  const good=openCandidateSource(input),group=input.shards.flatMap(x=>x.sources).find(x=>x.ref===input.ref&&x.path===input.path),cur=group.sections.find(x=>x.classification==="CURRENT_LABEL"),history=group.sections.find(x=>x.classification==="HISTORICAL_LABEL");
  let pass=0;const expect=(f,code)=>{let err;try{f()}catch(e){err=e.message}if(err!==code)throw Error("expected "+code+" got "+err);pass++};
  const current=good.read({start:cur.start,mode:input.ref===liveRef?"CURRENT":"HISTORY",liveRef});
  if(current.text!==input.content.split("\n").slice(cur.start-1,cur.end).join("\n")||current.authority!=="CANDIDATE_ONLY")throw Error("CURRENT_PARITY");pass++;
  const old=good.read({start:history.start,mode:"HISTORY",liveRef});if(old.text!==input.content.split("\n").slice(history.start-1,history.end).join("\n"))throw Error("HISTORY_PARITY");pass++;
  expect(()=>good.read({start:cur.start,mode:"CURRENT",liveRef:"0".repeat(40)}),"NOT_LIVE_CURRENT");
  expect(()=>good.read({start:history.start,mode:"CURRENT",liveRef}),"NOT_LIVE_CURRENT");
  expect(()=>good.read({start:cur.start,mode:"HISTORY",liveRef,maxBytes:1}),input.ref===liveRef?"LIVE_CURRENT_NOT_HISTORY":"SECTION_BUDGET_EXCEEDED");
  expect(()=>good.read({start:history.start,mode:"HISTORY",liveRef,maxBytes:1}),"SECTION_BUDGET_EXCEEDED");
  expect(()=>openCandidateSource({...input,content:input.content+"x"}),"SOURCE_BYTES_MISMATCH");
  expect(()=>openCandidateSource({...input,shards:[...input.shards,...input.shards]}),"LOCATOR_ID_MISMATCH");
  expect(()=>openCandidateSource({...input,blob:"0".repeat(40)}),"LOCATOR_ID_MISMATCH");
  return {checks:pass,headings:good.headingCount,currentBytes:bytes(current.text).length,historyBytes:bytes(old.text).length};
}
export {runCandidateTests};
