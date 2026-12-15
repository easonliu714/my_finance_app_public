// Read-only transport factory. Inject repository-scoped authenticated connector read functions; no credentials or write methods.
function createGov02Transport({fetchJson,fetchBlobText}) {
  const valid = value => {if(!/^[0-9a-f]{40}$/.test(value))throw Error("INVALID_GIT_ID");return value;};
  return {
    async readHead(){const v=await fetchJson("/git/ref/heads/issue-13-invoice-award-official-data");if(v.ref!=="refs/heads/issue-13-invoice-award-official-data"||v.object.type!=="commit")throw Error("HEAD_REF_MISMATCH");return valid(v.object.sha);},
    async readCommit(sha){const v=await fetchJson("/git/commits/"+valid(sha));return {sha:v.sha,tree:v.tree.sha};},
    async readTree(sha){return fetchJson("/git/trees/"+valid(sha)+"?recursive=1");},
    async readBlob(sha){return fetchBlobText(valid(sha));}
  };
}
export {createGov02Transport};
