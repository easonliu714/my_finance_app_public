// Read-only candidate core. Caller supplies verified immutable tree metadata and explicit live ref. No network or cutover.
function bytes(s){return encodeURIComponent(s).replace(/%([0-9A-F]{2})/g,(_,h)=>String.fromCharCode(parseInt(h,16)))}

function sha1(s){let n=s.length,arr=new Uint8Array(Math.ceil((n+9)/64)*64);for(let i=0;i<n;i++)arr[i]=s.charCodeAt(i);arr[n]=128;let v=new DataView(arr.buffer);v.setUint32(arr.length-4,n*8);let h=[0x67452301,0xefcdab89,0x98badcfe,0x10325476,0xc3d2e1f0],w=new Int32Array(80),rot=(x,k)=>(x<<k)|(x>>>(32-k));for(let p=0;p<arr.length;p+=64){for(let i=0;i<16;i++)w[i]=v.getInt32(p+i*4);for(let i=16;i<80;i++)w[i]=rot(w[i-3]^w[i-8]^w[i-14]^w[i-16],1);let [a,b,c,d,e]=h;for(let i=0;i<80;i++){let f,k;if(i<20){f=(b&c)|(~b&d);k=0x5a827999}else if(i<40){f=b^c^d;k=0x6ed9eba1}else if(i<60){f=(b&c)|(b&d)|(c&d);k=0x8f1bbcdc}else{f=b^c^d;k=0xca62c1d6}let t=(rot(a,5)+f+e+k+w[i])|0;e=d;d=c;c=rot(b,30);b=a;a=t}h=h.map((x,i)=>(x+[a,b,c,d,e][i])|0)}return h.map(x=>(x>>>0).toString(16).padStart(8,"0")).join("")}

function sections(s){let lines=s.split("\n"),a=[];for(let i=0;i<lines.length;i++){let heading=lines[i];if(/^#{1,6} /.test(heading))a.push({start:i+1,heading,classification:/^#{1,6} CURRENT\b/.test(heading)?"CURRENT_LABEL":/^#{1,6} HISTORICAL\b/.test(heading)?"HISTORICAL_LABEL":"UNCLASSIFIED"})}return a.map((x,i)=>({...x,end:i+1<a.length?a[i+1].start-1:lines.length}))}

// Whole-source candidate budget is separate from the 48 KiB section budget.
const MAX_CANDIDATE_SOURCE_BYTES = 2 * 1024 * 1024;

function assertCandidateSourceByteCount(byteCount){
  if(!Number.isSafeInteger(byteCount)||byteCount<1)throw Error("SOURCE_BYTES_MISMATCH");
  if(byteCount>MAX_CANDIDATE_SOURCE_BYTES)throw Error("SOURCE_SIZE_BUDGET_EXCEEDED");
}

// Count before encodeURIComponent allocates its encoded copy. Under-reporting
// a connector body cannot move it into the hash or heading parser.
function assertCandidateSourceContent(content, byteCount){
  assertCandidateSourceByteCount(byteCount);
  if(typeof content!=="string"||content.length>byteCount)throw Error("SOURCE_BYTES_MISMATCH");
  let total=0;
  for(let i=0;i<content.length;i++){
    const code=content.charCodeAt(i);
    if(code<0x80)total++;
    else if(code<0x800)total+=2;
    else if(code>=0xd800&&code<=0xdbff){
      const low=content.charCodeAt(++i);
      if(!(low>=0xdc00&&low<=0xdfff))throw Error("SOURCE_BYTES_MISMATCH");
      total+=4;
    }else{
      if(code>=0xdc00&&code<=0xdfff)throw Error("SOURCE_BYTES_MISMATCH");
      total+=3;
    }
    if(total>byteCount)throw Error("SOURCE_BYTES_MISMATCH");
  }
  if(total!==byteCount)throw Error("SOURCE_BYTES_MISMATCH");
}

function assertCandidatePath(path){
  if(!["docs/PROJECT_ROADMAP_PR_ISSUE_CLOSURE_AUDIT.md","docs/PROJECT_UI_API_DB_FEATURE_TREE.md"].includes(path))throw Error("INVALID_SOURCE_ID");
}

function assertCandidateLocator({shards,ref,path,blob}){
  assertCandidatePath(path);
  if(!/^[0-9a-f]{40}$/.test(ref)||!/^[0-9a-f]{40}$/.test(blob))throw Error("INVALID_SOURCE_ID");
  const matches=shards.flatMap(x=>x.sources).filter(x=>x.ref===ref&&x.path===path);
  if(matches.length!==1||matches[0].blob!==blob)throw Error("LOCATOR_ID_MISMATCH");
  return matches[0];
}

function assertCandidateReadRequest({start,maxBytes=49152}){
  if(!Number.isInteger(maxBytes)||maxBytes<1||maxBytes>49152)throw Error("INVALID_BUDGET");
  if(!Number.isSafeInteger(start)||start<1)throw Error("UNKNOWN_HEADING");
}

// The exact locator may refuse before body transfer; it never authorizes
// success without openCandidateSource's downstream full source verification.
function requireCurrentLocatorSection(locator,start,maxBytes=49152){
  if(!Array.isArray(locator.sections))throw Error("LOCATOR_RANGE_MISMATCH");
  const matching=locator.sections.filter(section=>section?.start===start);
  if(matching.length>1)throw Error("LOCATOR_RANGE_MISMATCH");
  if(matching.length===0)throw Error("UNKNOWN_HEADING");
  if(matching[0].classification!=="CURRENT_LABEL")throw Error("NOT_LIVE_CURRENT");
  // The section includes its heading bytes exactly, even with an empty body.
  // The locator can refuse an impossible budget only; success still requires
  // authenticated body, complete range parity and the final actual byte count.
  const {heading}=matching[0];
  if(typeof heading!=="string"||heading.length===0)throw Error("LOCATOR_RANGE_MISMATCH");
  if(heading.length>maxBytes)throw Error("SECTION_BUDGET_EXCEEDED");
  if(heading.includes("\n"))throw Error("LOCATOR_RANGE_MISMATCH");
  let headingBytes;
  try{headingBytes=bytes(heading).length;}
  catch{throw Error("LOCATOR_RANGE_MISMATCH");}
  if(headingBytes>maxBytes)throw Error("SECTION_BUDGET_EXCEEDED");
}

function openCandidateSource({shards,ref,path,blob,byteCount,content}){
  const locator=assertCandidateLocator({shards,ref,path,blob});
  assertCandidateSourceContent(content,byteCount);
  const binary=bytes(content);
  if(binary.length!==byteCount||sha1("blob "+binary.length+"\0"+binary)!==blob)throw Error("SOURCE_BYTES_MISMATCH");
  const actual=sections(content),stored=locator.sections;
  if(actual.length!==stored.length||actual.some((x,i)=>["start","end","heading","classification"].some(k=>x[k]!==stored[i][k])))throw Error("LOCATOR_RANGE_MISMATCH");
  if(actual.filter(x=>x.classification==="CURRENT_LABEL").length!==1)throw Error("CURRENT_AMBIGUOUS");
  const lines=content.split("\n");
  return {headingCount:actual.length,read({start,mode,liveRef,maxBytes=49152}){
    if(mode!=="CURRENT"&&mode!=="HISTORY")throw Error("INVALID_MODE");
    assertCandidateReadRequest({start,maxBytes});
    const x=actual.find(v=>v.start===start);
    if(!x)throw Error("UNKNOWN_HEADING");
    if(mode==="CURRENT"&&(ref!==liveRef||x.classification!=="CURRENT_LABEL"))throw Error("NOT_LIVE_CURRENT");
    if(mode==="HISTORY"&&x.classification==="CURRENT_LABEL"&&ref===liveRef)throw Error("LIVE_CURRENT_NOT_HISTORY");
    const value=lines.slice(x.start-1,x.end).join("\n");
    if(bytes(value).length>maxBytes)throw Error("SECTION_BUDGET_EXCEEDED");
    return {ref,path,blob,start:x.start,end:x.end,mode,authority:"CANDIDATE_ONLY",text:value};
  }};
}
export {bytes, sha1, assertCandidateSourceByteCount, assertCandidatePath, assertCandidateLocator, assertCandidateReadRequest, requireCurrentLocatorSection, openCandidateSource};
