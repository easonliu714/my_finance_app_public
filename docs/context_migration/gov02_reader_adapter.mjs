import {assertCandidatePath, assertCandidateLocator, openCandidateSource} from './gov02_candidate_reader.mjs';

// Transport is read-only and must return authenticated repository metadata.
// Re-read the branch after the blob read; never infer live authority from a locator.
export async function readLiveCandidate({transport, shards, path, start, maxBytes}) {
  assertCandidatePath(path);
  const liveRef = await transport.readHead();
  if (!/^[0-9a-f]{40}$/.test(liveRef)) throw Error('INVALID_LIVE_REF');
  const commit = await transport.readCommit(liveRef);
  if (commit.sha !== liveRef || !/^[0-9a-f]{40}$/.test(commit.tree)) throw Error('COMMIT_MISMATCH');
  const tree = await transport.readTree(commit.tree);
  if (tree.sha !== commit.tree || tree.truncated !== false) throw Error('TREE_UNVERIFIED');
  const entries = tree.tree.filter(x => x.path === path);
  if (entries.length !== 1 || entries[0].type !== 'blob' || entries[0].mode !== '100644' || !Number.isSafeInteger(entries[0].size) || entries[0].size < 1) throw Error('TREE_PATH_MISMATCH');
  const entry = entries[0];
  // Reject out-of-scope requests before reading any repository file body.
  assertCandidateLocator({shards, ref:liveRef, path, blob:entry.sha});
  const content = await transport.readBlob(entry.sha);
  const source = openCandidateSource({shards, ref:liveRef, path, blob:entry.sha, byteCount:entry.size, content});
  const result = source.read({start, mode:'CURRENT', liveRef, maxBytes});
  if (await transport.readHead() !== liveRef) throw Error('HEAD_DRIFT');
  return result;
}
