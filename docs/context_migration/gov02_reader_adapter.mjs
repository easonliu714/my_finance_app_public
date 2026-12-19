import {assertCandidateSourceByteCount, assertCandidatePath, assertCandidateLocator, assertCandidateReadRequest, requireCurrentLocatorSection, openCandidateSource} from './gov02_candidate_reader.mjs';
import {buildTransactionCompatibility} from './gov02_transaction_crosswalk.mjs';
import {shippedTransactionCandidateLocators} from './gov02_transaction_current_locators.mjs';

// Transport is read-only and must return authenticated repository metadata.
// Re-read the branch after the blob read; never infer live authority from a locator.
export async function readLiveCandidate(args) {
  return readCurrentAtRef(args);
}

// Opt-in composition: evidence is caller-supplied immutable pinned bytes,
// never fetched by the adapter or added to the canonical path allowlist.
export async function readLiveCandidateWithTransactionPreflight(args, evidence) {
  assertCandidatePath(args.path);
  assertCandidateReadRequest(args);
  if (!evidence) throw Error('TRANSACTION_PREFLIGHT_REQUIRED');
  const compatibility = buildTransactionCompatibility(evidence);
  // Only omitted locators request the shipped immutable A pair. Explicit
  // empty, stale, duplicate or wrong caller-supplied locators still fail closed.
  const shards = args.shards === undefined
    ? shippedTransactionCandidateLocators()
    : args.shards;
  const candidate = await readCurrentAtRef({...args, shards}, compatibility.source.commit);
  return {authority: 'CANDIDATE_ONLY', candidate, compatibility};
}

async function readCurrentAtRef({transport, shards, path, start, maxBytes}, requiredRef) {
  assertCandidatePath(path);
  assertCandidateReadRequest({start,maxBytes});
  const liveRef = await transport.readHead();
  if (!/^[0-9a-f]{40}$/.test(liveRef)) throw Error('INVALID_LIVE_REF');
  if (requiredRef !== undefined && liveRef !== requiredRef) throw Error('TRANSACTION_PREFLIGHT_REF_MISMATCH');
  const commit = await transport.readCommit(liveRef);
  if (commit.sha !== liveRef || !/^[0-9a-f]{40}$/.test(commit.tree)) throw Error('COMMIT_MISMATCH');
  const tree = await transport.readTree(commit.tree);
  if (tree.sha !== commit.tree || tree.truncated !== false) throw Error('TREE_UNVERIFIED');
  const entries = tree.tree.filter(x => x.path === path);
  if (entries.length !== 1 || entries[0].type !== 'blob' || entries[0].mode !== '100644' || !Number.isSafeInteger(entries[0].size) || entries[0].size < 1) throw Error('TREE_PATH_MISMATCH');
  const entry = entries[0];
  assertCandidateSourceByteCount(entry.size);
  // Reject out-of-scope requests before reading any repository file body.
  const locator = assertCandidateLocator({shards, ref:liveRef, path, blob:entry.sha});
  requireCurrentLocatorSection(locator,start,maxBytes);
  const content = await transport.readBlob(entry.sha);
  const source = openCandidateSource({shards, ref:liveRef, path, blob:entry.sha, byteCount:entry.size, content});
  const result = source.read({start, mode:'CURRENT', liveRef, maxBytes});
  if (await transport.readHead() !== liveRef) throw Error('HEAD_DRIFT');
  return result;
}
