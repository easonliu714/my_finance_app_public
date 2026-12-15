## CURRENT — 2026-12-13 Asia/Taipei | #50 bounded Owner sorted batch-chain audit

Prior exact 46df978b5dbaa564493e5c2fe3854abca2d2ffbb CI151 run49088915904 SUCCESS; 19 offline tests including three output custody regressions PASS, Lab signer/permissions checks PASS, artifact16665198657 active; independent ZIP/APK bytes not verified in this round. Reuse existing partial batch and chain validators for explicit 115-05-06 SORTED scope, exact pinned PDF bytes/hash, 77000 pages x 50 tokens, bounded row/directory intake and cross-batch ordering; reject wrong role/count; exclusive new output prevents source/evidence alias and race overwrites. Legacy scope retained. Two synthetic chain regressions authored, no actual #49 native export or PDF/device run; extraction completeness UNATTESTED, global NOT_WIN/production HOLD. Successor exact CI required.

## HISTORICAL — 2026-12-13 Asia/Taipei | #50 read-only host audit output custody

Prior exact ad2c33e9cdd3b297f2ec80042dbaf8a9af520ce8 CI150 run49071065057 SUCCESS; 16 offline structural tests PASS, Lab signer check PASS, artifact16658671532 active at read (independent actual ZIP/APK verification not performed this round). Host audit previously used write_text on an arbitrary output path, including input/evidence aliases. Reject existing paths including symlinks before scan and create a new report exclusively; return HOLD on concurrent creation/I/O error. Three synthetic regressions cover source and report alias preservation, output race and normal new report. Use a new output filename on every invocation. Local tests NOT_RUN; successor CI required. No native, signing, PDF provenance, independent negative or production authority changes. Actual source runtime/device HOLD.

## HISTORICAL — 2026-12-12 Asia/Taipei | #50 distinguish dual-period source pins in APK evidence

CI148 historical APK static verification PASS; its TARGET_PERIOD is the legacy 115-07-08 single-PDF route, not the separate #49 Owner-attested May-June source pair. The existing LabL1DispatchFence already pins distinct 115-05-06 sorted/draw hashes. Add a build-time fail-closed parity check for both exact role pins and record the two scopes separately in APK authority evidence; role swap, missing and duplicate pin regressions authored. No actual PDF import, global negative, device result, production activation, signer or permission change. Successor CI and APK inspection required; prior CI148 artifact remains historical exact-head evidence. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-12 Asia/Taipei | #50 Lab APK compiled identity and CRC delivery gate

Parent 5e305b8567030b47c8c92d3aedb250071fbd4898 exact CI147 run47729433356 SUCCESS historical; artifact16020889981 expired 2026-12-12 09:37:22+08:00, no live APK. Prior workflow reported overwrite-ready from static inputs/signature alone. Extend existing permission gate to verify aapt actual isolated package and expected build code/name, reject missing/duplicate/mismatched metadata, verify ZIP member uniqueness, required manifest/dex and full CRC; retain actual permissions and pinned Lab signer. Record static gates separately and overwrite readiness HOLD_DEVICE_REQUIRED. Four authored Python tests cover metadata, permission-package mismatch, CRC/missing/duplicate ZIP and CLI. No signing identity, retention, production permission or official PDF runtime change. Successor exact CI/artifact inspection and Android install/device remain HOLD. Owner-attested source acceptance preserved; no global NOT_WIN. A canonical sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-07 09:26 Asia/Taipei | #50 G06/G07 dual-session resource observation

Owner-direct SOURCE+TEST parent da0f4e6e626dba799cd42933dcbf0cdfb5f3d639 exact CI146 run47616371048 SUCCESS, 82 focused tests; static exact artifact evidence #50 comment7457312504 and G checkpoint7457300338, scheduled original verifier persistence 1e24c5e8 checkpoint7466031501. Prior static evidence is not valid for successor. Existing native memory sampling already records PSS/RSS/heap and process exit UNKNOWN; dual branch lacked role/page begin and explicit post-session/cleanup samples. Add bounded diagnostic attempt counts, role/page begin, elapsed session duration and cleanup-after-join event using existing logger. No raw tokens/paths in new detail, no new network/permission, no changed receipt, lease or decision authority; never infer complete coverage or OS process exit. One JVM test covers bounded counts, invalid values, no positive without both roles and global HOLD. Local NOT_RUN; exact successor CI required. Actual Android resource/kill/upgrade, real PDF independent negative, UAT remain HOLD. Formal A sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-06 14:04 Asia/Taipei | #50 G07 visible startup fence HOLD

Owner-direct SOURCE+TEST parent ab4a41f968b74bbaeffec18a5fbe90bfb490dffc CI145 run47532430123 SUCCESS, 79 focused tests. Prior exact APK artifact15937349110 independently verified static scope in #50 evidence7449004647/G checkpoint7448993341; not evidence for successor. Existing recoverOwnerOpen handles V2–V5 and leaves V1, requireClear guards dispatch; page startup formerly logged StateError but displayed ready and reset in-memory lock. Reuse both functions on production and fixture startup; retain visible L1_NATIVE_RECOVERY_HOLD and May-June unresolved flag if any marker remains, no automatic retry/session restoration, keep diagnostics available. Add actual new page-state tests for absent terminal, valid V5 terminal and legacy V1 marker; preserve marker/receipt/cursor73, zero channel dispatch. Synthetic widget restart, NOT Android kill/upgrade/resource or real PDF evidence. Local tests NOT_RUN; successor exact CI and APK static validation required. #50 real positive/independent negative/device/UAT HOLD, no production activation, no formal version/signing change. Formal A sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-05 22:45 Asia/Taipei | #50 V5.8e CI144 viewport hit-test repair

Owner-direct TEST_ONLY parent 48f8456e644649a0c695a9104811687a7942d3cf CI144 run47531716636 job145710170563 FAILURE 77 pass/2 fail. First four page actions and role-open command assertion progressed beyond CI143; both fail at dual-action tap line539 with explicit hit-test warning (clipped offset 400,80), empty action log. Center target with Scrollable.ensureVisible alignment 0.5 after reveal, dismiss focus after text entry, assert hitTestable before each action tap. No warning suppression, no removed tests/timeout increase or native/runtime changes. Local NOT_RUN, exact successor CI required. Real PDF/negative/resource/UAT HOLD. A formal CURRENT synced at 34ad6e3f checkpoint7439772642, G candidate delta e4b16fdc checkpoint7439824587; latest repair follow-up documented here and #50. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-05 22:36 Asia/Taipei | #50 V5.8e CI143 host-clock repair

Owner-direct TEST_ONLY parent 5d66fbef75249232831a0fa578b656bdef1aac80 exact CI143 run47497743166 job145604575112 FAILURE at L1 cursor recovery regression: 77 passed/2 failed, both 8s timeout at first sorted picker tap (line512, action await line503), not native PDF. Cross-zone waiting on fake-clock Completer inside tester.runAsync is consistent with failure before any channel dispatch; replace with bounded fake-clock pumps and short real I/O yields, inspect per-action log slice, preserve positive/negative marker/receipt and channel assertions. No production source change, no timeout increase, no tests removed. Local NOT_RUN, exact successor CI required; real PDF/device/independent negative/resource HOLD. A formal sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-05 16:08 Asia/Taipei | #50 V5.8e page to MethodChannel synthetic custody regression

Owner-direct SOURCE+TEST parent a5cd6dc7350cc7b1e7de35a1a422c0a7916f9c9f exact CI142 run47483969570 SUCCESS job145561198279, native JVM/focused Flutter/analyze/build/signer steps passed. Add test-only fixture directory/picker seams (no injected verified flags), positive and failure actual page actions through pair verification, sequential owner-open, real Dart fence and mocked pdf_text MethodChannel; check marker before dispatch, role arguments, retained terminal and positive-only release/relock. Existing production entry uses platform-backed paths, no native or formal ledger change. Synthetic host mock is not real Android PDF evidence; local NOT_RUN, successor exact CI required (including test harness timing). #50 full real PDF/independent negative/resource/UAT HOLD. A canonical sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-05 13:25 Asia/Taipei | #50 V5.8e widget presentation gate regression

Owner-direct SOURCE+TEST parent 9960bd485bd0b0b8f4ded69896593f19edba136d exact CI141 run47454537794 SUCCESS (job145464530066 native JVM, focused Flutter, analyzer, APK build/signer/artifact); confirms prior autonomous source blob reused unchanged. Extract only existing dual-positive button presentation predicate to LabMayJuneDualPositiveAction; page retains same _run callback, candidate validation and durable/native fences. Add actual page Widget test for initialization/pair HOLD and a real button tap test for all four individual gate failures, enabled callback and re-lock; existing focused evidence bundle test is already included in Lab CI. No new test authority or bypass; standalone enabled button test is NOT a full page positive/native route test. Local NOT_RUN; exact successor CI, full positive page/native route and real PDF/independent negative/resource/Owner UAT HOLD. Formal A dual-governance sync pending, no production activation/signing/version/ledger change. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-05 08:25 Asia/Taipei | #50 V5.8e CI140 repair via autonomous checkpoint

Autonomous partial source blob 593a1c596acdc38209db1b87b88480b87aa8a07c, #47 comment7426960907 at 07:19, verified exact content independently. Parent 1ef9e2286ed687cf19ba0e4e7bf9666d5aa29098 CI140 run47336522993 job145053183778 FAILURE first at L1 cursor recovery regression: Dart line1226 unterminated raw regex string, subsequent duplicate UI source suffix. Owner-direct reuse of unchanged autonomous blob; removing only intended V5.8e action/button/page onChanged yields exact predecessor f863c05a source (53093 chars), preserving previous functionality. Root cause consistent with JS replacement string interpreting dollar-single-quote as suffix substitution in previous Owner-direct patch. Add static source shape regression for exact regex and two build methods; local TEST NOT_RUN. No test weakening. New exact CI required; V5.8d narrow closure unchanged. Real PDF/widget/device evidence HOLD, no production activation, signing/version/ledger change. A formal dual governance sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-04 20:37 Asia/Taipei | #50 V5.8e explicit dual positive UI

Owner-direct SOURCE+TEST parent f863c05abea22165c8bda256b98aa1c449877e2a exact Lab CI #139 run47264137152 SUCCESS, job144810524568 native JVM, focused Flutter, Analyze and build/signer/artifact steps success. Reviewed PdfTextPlugin channel name/args/ack, strict dual admission, service role-bound receipt/marker and non-exported manifest. V5.8d code+host CI scope accepted only; #50 actual PDF/runtime/negative/resource/Owner UAT remains OPEN/HOLD. V5.8e adds an explicit guarded UI button using existing page/candidate inputs and dispatchDualPositive; only validated positive returns a diagnostic label; failure retains unresolved state, page/candidate edits clear stale text, existing single-role actions remain. Add native miss mock regression and static UI source-contract check (not widget/real-device test). Local NOT_RUN; successor exact CI required. No release/version/signing/ledger change; A formal dual governance sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-04 12:04 Asia/Taipei | #50 V5.8d dedicated dual channel adapter

Owner-direct SOURCE+TEST parent a643d6259568bf39285216ebf4647f17ee8fc757 exact #138 run47234685181 SUCCESS. LabL1DispatchFence.dispatchDualPositive uses the existing V5 reservation, explicit draw/sorted file roles, exact dual candidate/page/request command, native bool acknowledgement and bounded retained receipt poll (10 minutes maximum), rejects identical/non-file source, stale receipt, non-running/non-complete status; completeDualPositive alone releases marker. No legacy result deletion or fallback. Native still verifies actual role-pinned bytes, no UI or actual Android PDF evidence. Five mock MethodChannel tests: exact pins/positive retained receipt, false acknowledgement, stale request, timeout, same source before dispatch. Local tests NOT_RUN; exact successor CI required. V5.8d work order closure only after exact CI/DoD review; next V5.8e UI. Cross-line canonical sync pending, formal C500 disabled, signed/device/merge HOLD. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-04 08:12 Asia/Taipei | #50 V5.8d Dart reservation orchestration

Owner-direct SOURCE+TEST parent 5e1039c134c32cd75e59437aad18f71feb7b840f exact #137 run47141758483 SUCCESS. Add runDualPositive (reserve before invoking dispatcher exactly once per accepted reservation, never caller-supplied reserve), requireDualReservation and readDualReceipt (existing bounded non-link reader and exact identity), reuse completeDualPositive for release. Existing recovery and receipt validation retained. Explicitly reject V5 commands at legacy _runPlatformProbe before source/result access so generic receipt deletion cannot touch V5. Four new host tests cover live reserve-before-dispatch, retained positive, duplicate retry, exception, no receipt, symlink and malformed receipt. Local tests NOT_RUN; new exact CI required. Dedicated V5 channel polling adapter with two role paths remains next (no UI wiring yet), then V5.8e. No actual PDF UAT or production activation. A cross-line sync pending; no version/signing/main/merge/ledger change. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-03 23:40 Asia/Taipei | #50 V5.8d channel admission slice

Owner-direct SOURCE+TEST, parent 5ab5c8a7487e61e03c7d60991b3d4cf252a70d56 exact CI #136 run47106906091 SUCCESS. Reuse LabL1MayJuneDualDispatch.parse/requireMarker and LabL1DrawResultPath.requireNew at PdfTextPlugin.startPlatformPdfProbe before Intent creation, accept sorted_pdf_path only with valid V5 command, reject absent/wrong-type/blank/same-path extra and any extra on legacy routes. Existing service-side role-pinned bytes and marker checks retained. Two host tests cover positive admission, missing/mismatched reservation, invalid command/path/extra and retained receipt; tests NOT_RUN locally, new exact CI required. No Dart orchestration/UI/real PDF/UAT/production activation. NEXT V5.8d Dart reserve-once and bounded retained receipt, then V5.8e UI. A canonical cross-line sync pending, no main/merge/ledger/version/signing change. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-03 08:09 Asia/Taipei | #50 V5.8c isolated worker admission and terminal publication

Owner-direct SOURCE+TEST parent e96d607679664ccbc0041551dfeaff6cf2a784fa exact #135 run46900503717 SUCCESS 2026-12-02 22:24:23. Add strict dual command and sorted-path extra, exact bounded no-link Dart V5 marker admission before any result/renderer, reuse requireNew result path, existing isolated lease and heartbeat. Invoke executeForReceipt sequential native role snapshots; only positive stages complete; final UTF8 metadata-inclusive cap4096 and marker recheck after cleanup under lease monitor; failures/misses leave HOLD. No channel/UI dispatch yet. Exact marker canonical ordered JSON+LF intentionally fail closed on format drift. Three host tests for command/marker/cap, existing lease tests retained; local NOT_RUN, successor exact CI needed. Actual PDF/resource/cleanup runtime evidence and UAT HOLD; service-local lease is not OS process-exit proof. A 3bdd07ad #1562 SUCCESS signed version HOLD. Pre-fix 2/4/8h zero commits; latest 07:15 run5049af4a-4248-8329-9549-1ad3c98a7955 reports 5 API, nine rounds 56 API zero patch; reliability FAIL root UNKNOWN. Next V5.8d guarded channel/Dart fence and V5.8e UI; canonical cross-line sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-02 22:12 Asia/Taipei | #50 V5.8b bounded terminal staging

Owner-direct SOURCE+TEST parent 6864d3e24cad09eb59f64655d6ac46eec870b2ce exact #134 run46868555466 SUCCESS 19:19:44. Native V5 positive receipt encoder matches existing Dart completeDualPositive fields; reuse Oracle positive validation with pinned source metadata, exact request/candidate/page/outcome, detached tokens, fixed ASCII-only schema and 4096 UTF-8 cap. executeForReceipt stages a receipt only after its own executeWithEvidence returns positive with exactly one admitted pair; HOLD returns no complete receipt. No terminal file write or service/channel/UI dispatch yet; actual publication must follow existing lease/cleanup and recheck final augmented bytes. Three synthetic JVM tests for exact schema/max bounds and malformed requests/outcomes/probes; local NOT_RUN, successor CI required. No actual PDF or production authority. Next V5.8c service lease/cleanup, then channel/Dart fence and UI. A 3bdd07ad #1562 SUCCESS, signed version HOLD. Pre-fix 2/4/8h no autonomous commit, one owner-direct in 4/8h; 21:15 run6187da80-e150-8331-9bb0-8b0c44524395 reported 3 reads zero patch, STALLED_ESCALATE. Canonical cross-line sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-02 19:08 Asia/Taipei | #50 V5.8a evidence publication admission

Owner-direct completion of autonomous partial checkpoint7340505393, parent 8569e0651e5544583160c0dbd89a5ffa39667ae5 exact #133 run46793189430 SUCCESS 10:19:06. Independently read back autonomous source849f85c61bc1d34d679fc556e8c4aff10917765e and teste8fbbe03d2cb8c32c764af6c254ab46abd446612; retain detached unmodifiable token lists, execute compatibility and gate-only evidence callback. Extract internal admission seam used by executeWithEvidence, existing OwnerPositiveGate unchanged. Add two JVM tests for positive callback exactly once with detached full-role probes, and zero callback on eight HOLD variants (partial page, candidate mismatch, sorted order, source digest, swapped roles, miss, draw/sorted read budgets). Synthetic pinned metadata fixtures only; not actual byte or native session evidence. Local tests NOT_RUN; exact successor CI required. No service/channel/UI dispatch, formal WIN/NOT_WIN, real PDF UAT or production activation. Next V5.8b terminal receipt from admitted native evidence, then service lease/cleanup, channel/Dart fence and UI. A PR45 3bdd07ad #1562 SUCCESS, signed version HOLD. Pre-fix 2/4/8h A/B no commits; autonomous partial blobs verified, 18:15 run ae89d6f9-77c4-8324-b0ed-3c86a6ec600f reported four API reads, no new patch. Owner-direct completion not counted as autonomous commit. Canonical cross-line sync pending. OWNER_ACTION=NONE.

## HISTORICAL — 2026-12-02 09:15 Asia/Taipei | #50 V5 custody candidate

Autonomous Writer resumes parent 26d82d686736cd882f33ad61c718d81d44fad65a with persisted source cc46d05f25063eb56e61fd3a847159afa075478a and test 726aa5044cc3201fe66c4d81d3c8244d20c834a2 (checkpoint 7328960409). V5 dual-role exclusive marker, terminal admission and restart recovery candidate; synthetic positive/negative tests authored, execution NOT_RUN. No service/channel/UI dispatch, actual PDF evidence, production activation or owner UAT. Exact successor CI required; cross-line canonical sync pending. Preserve V1–V4 and July–August cursor.

## HISTORICAL — 2026-12-01 19:55 Asia/Taipei | #50 Native sequential point-of-use core

Owner-direct SOURCE+TEST parent f67859da9128280a0a214841031dbc3021acfc70 exact #131 run46624227249 SUCCESS 18:20:58. Autonomous Writer repaired #130 regression at 18:12:20 via f67859da (native bridge exact50 admission and complete synthetic fixtures, checkpoint7307832369); independent readback confirms source/test/CI. Pre-fix 2/4h B one autonomous/A zero, 8h B one autonomous + one Owner-direct/A zero; latest 19:15 validation-only. Add LabL1MayJunePlatformPositiveSession execute core: same native invocation sequentially opens actual role-pinned read-only snapshots, closes each renderer, collects selected draw page then bounded sorted search, constructs source metadata from snapshots and binds locally collected probe identities to existing OwnerPositiveGate. No caller tokens/session bool, no direct PDFium, no global absence. Share bounded page text reader with existing single-role worker. Four synthetic JVM collector tests; no local tests, real native execution, service/channel dispatch or durable dual terminal marker yet. Exact successor CI required; next V5 custody and isolated worker route, real PDF/resource/independent negative/UAT HOLD. A 3bdd07ad #1562 SUCCESS signed version HOLD. No production activation or owner action; canonical cross-line sync pending.

## HISTORICAL — 2026-12-01 12:23 Asia/Taipei | #50 Native Oracle complete-page admission

Owner-direct SOURCE+TEST parent 83d6161756313e173f6ddf50ee169974a4bdd511 exact #129 run46540246091 SUCCESS 08:00:35. Native Oracle probeValid previously accepted 1..50 tokens, permitting plausible incomplete pages despite worker exact50 contract, and allowed role-independent 1..77000 reads. Enforce exact50 unique full10 per positive page and draw single-page/sorted max17 reads (reuse existing worker constant); independent negative proof requirements unchanged. Synthetic fixtures updated to full50; two additional focused JVM tests for 1/2/49 valid tokens with candidate and role read budgets incl sorted negative. Local tests NOT_RUN; successor exact CI required. UI concordance remains diagnostic only; native independent point-of-use session, actual PDF, negative/resource proof and UAT HOLD. A 3bdd07ad #1562 SUCCESS signed #1501 failure version HOLD. Pre-fix 2/4h both zero, 8h B one Owner-direct/A zero; 12:15 Writer 6d4bffda-8e54-832a-896a-95d5cba9bd0a reported 7 reads and no patch, V1.2 delivery FAIL. No production activation or owner action. Next exact CI then independent native dual-role session execution; do not infer authority from UI.

## HISTORICAL — 2026-12-01 07:49 Asia/Taipei | #50 G6 UI-session candidate custody

Owner-direct SOURCE+TEST parent da9caafae7a57012fa83d31a9c18046e6af8035e exact #128 run46414757080 SUCCESS. Add in-memory UI evidence session after both pinned roles open; invalidate on selection/reverify/reopen; immutable draw tokens/page/request from existing runDrawPage, correlate only with existing V4 validated sorted result, same candidate and distinct request IDs; no cross-session/restart reuse, sampled miss HOLD. Diagnostic UI concordance only, NOT native independent same-session attestation or formal Oracle activation. One focused Dart test covers match/missing/stale/wrong candidate/hash/request/miss/immutable copy. Local tests NOT_RUN; exact successor CI required. Next independent native PositiveGate integration and real PDF, negative/resource evidence. A 3bdd07ad #1562 SUCCESS signed version HOLD. Pre-fix 2/4/8h both branches zero; Writer 07:15 run a633fe8d-8e88-8333-9bc9-5fef92458c97 reported 3 reads no patch/commit; #50 bootstrap7281614080 verified. No owner action or production activation.

## HISTORICAL — 2026-11-30 19:59 Asia/Taipei | #50 G5.3 sorted Flutter dispatch

Owner-direct SOURCE+TEST parent 32e19da567114a1856a5868b860a45cec50e0c54 exact Lab #127 run46329320005 SUCCESS at 08:39:49. Existing pair verification now checks both native SHA keys (confirmed actual Kotlin map); sorted UI explicit full10, verified pair/open guard, stale result reset, V4 reservation before native dispatch and validated result before diagnostic display. Live sorted receipt collision/link refusal and bounded 4096-byte read; immutable validated result, no automatic redispatch or global NOT_WIN authority. Two focused boundary tests, no local Flutter execution, successor exact CI required. No real PDF runtime/owner acceptance. A PR45 3bdd07ad769a1a4617cfeddbec605ad308ae5be8 #1562 SUCCESS, signed #1501 version HOLD. Pre-fix 2/4/8h both branches zero; 19:15 Writer a05edd93-bd54-8325-8cfa-391daf9145c1 no repository API, STALLED_ESCALATE. Next exact CI then actual same-session dual-positive evidence, independent negative and performance/recovery. No owner action or production activation.

## HISTORICAL — 2026-11-30 08:28 Asia/Taipei | #50 V4 sorted durable fence

Owner-direct SOURCE+TEST parent c4fd057519cf1fb079dc38f08d045577a7f296b2 exact Lab #125 run46271359313 SUCCESS at 11/29 22:18:34. V4 sorted search reserves shared exclusive V1-V3 marker with fixed sorted SHA, full10 candidate, role/request. Completion requires exact native closed terminal, 77000 pages, 1..17 sampled reads, pinned identity, strict 50 increasing tokens and positive candidate or explicit null/empty bounded miss HOLD. Restart bounded receipt read retains marker on malformed/missing or mismatched evidence; no redispatch. Three focused Dart tests; beginSortedSearch is async so invalid candidate failures follow the Future error contract rather than throwing before expectLater. Local tests not run, successor CI required. No Flutter sorted dispatch yet, no actual PDF/device evidence. Next Flutter sorted UI + receipt collision refusal; same-session positive; independent full negative/resources/UAT HOLD. A PR45 3bdd07ad769a1a4617cfeddbec605ad308ae5be8 #1562 SUCCESS, signed #1501 version HOLD. Pre-fix 2/4/8h both branches zero; 08:15 Writer737d6694-d9bc-8322-b64c-e7647e8a2c21 four API reads, no patch/blob/commit; STALLED_ESCALATE. No owner action or production activation.

## HISTORICAL — 2026-11-29 22:07 Asia/Taipei | #50 bounded role-pinned sorted full10 native search

Owner-direct SOURCE+TEST parent 47d7bdd2a7b2d5f270c923d12545818c429cea41 exact Lab #124 run46133772382 SUCCESS. A PR45 HEAD3bdd07ad769a1a4617cfeddbec605ad308ae5be8 exact #1562 run46244328739 SUCCESS at 17:01:35; signed #1501 failure, version unchanged. Add explicit LAB_MAY_JUNE_SORTED_SEARCH:<full10> command, private new receipt admission before snapshots, sorted-role verified FD, exact 77000 pages, bounded 17 sampled pages each <=250000 chars, reuse strict Unicode/full10 50 unique extractor and require original increasing page order; match includes page/tokens/role/pinned SHA and diagnostic authority, sampled miss remains global HOLD, terminal after renderer cleanup/lease. Four synthetic JVM tests; no actual PDF text/order/device evidence or Flutter sorted dispatch fence yet. Next exact CI, then bind sorted operation to durable marker and UI + same-session dual positive; independent full negative/resources remain HOLD. Pre-fix 2/4h A/B zero, 8h A one owner-direct B zero; 21:15 run5b57a69d-3c14-8320-ae52-7dbcfefc6e35 no repo calls. A canonical governance next A source/test. No production activation or owner action.

## HISTORICAL — 2026-11-28 18:07 Asia/Taipei | #50 Flutter draw-page operation

Owner-direct SOURCE+TEST parent 4790fb9a9eae30de5508c1e30375ca06604401b6 exact #123 run46114541996 SUCCESS at 14:06:54. Add Flutter page input and extraction button gated on verified pair/isolated open; pinned draw SHA checked on pair verification; runDrawPage boundary reserves V3 marker through existing beforeDispatch, validates terminal before displaying immutable 50-token diagnostic list, preserves HOLD on failure, clears stale results on reselection/reverify/reopen, no overwrite of existing draw receipt. Three focused Dart boundary tests (not real UI/device execution); new CI required. No sorted full10/same-session/negative proof yet. 17:15 Writer zero delivery, no tool denial; before this repair A 0, B 0/0/3 in 2/4/8h, last 13:59 owner-direct, 13:15 autonomous. A #1560 SUCCESS, signed #1498 version guard HOLD; next A #52 correction/restore safety or B sorted role-pinned search. Preserve all existing fences and no production activation. Canonical A docs sync next A source/test.

## HISTORICAL — 2026-11-28 13:58 Asia/Taipei | #50 draw receipt pre-write path admission

Owner-direct SOURCE+TEST parent db6ab4f66cab09eb827a520a7dcb72796d9c4e3e; exact Lab #122 run46111513913 SUCCESS at 13:26:44 Taipei, autonomous 13:15 run e963a5a8-a068-8324-a2bd-ee6fe33fc1aa repaired V3 source and committed. Prior 11:11 f60bf9a V3 first CI failed; now source repair/negative tests green. Native draw-page previously called snapshot(running) before validating caller resultPath. Move command parsing and private receipt admission before all snapshots, require exact numeric request/name and existing canonical app files/issue13_cloud500_diag directory, reject existing receipt, symlink (including dangling), wrong directory/name; use validated canonical path for all draw snapshots. Four focused filesystem JVM tests, no local Android tests run, new exact CI required. This admission is for new draw-page operation only; not proof against concurrent filesystem replacement or all legacy routes. V1/V2/V3 fence retained; Flutter draw dispatch UI not yet wired. Next wire actual bounded page control with V3 begin/complete and pinned hash, then sorted role-bound full10 and same-session positive; independent negative, resources/kill/device remain HOLD. A exact #1560 SUCCESS, Signed #1498 version guard HOLD. Pre-fix 2h B1,4h/8h B2, A0; autonomous 13:15 confirmed, sustained cadence not yet established. A canonical docs sync next A source/test; no production activation.

## HISTORICAL — 2026-11-28 13:17 Taipei | #50 V3 source repair

Parent f60bf9a32bcbfdff774b996ecc82da1625b1c38f exact CI 46101693688 failed at L1 cursor recovery regression (step 13). Repair malformed regex and duplicated class tail, retain V3 recovery branch and V1/V2 behavior; add wrong stage/request/authority negative cases. Exact successor CI pending; no device, signing, or production claim.

## HISTORICAL — 2026-11-27 20:17 Asia/Taipei | #50 native bounded draw-order page extraction

Owner-direct SOURCE+TEST parent bec548875f633cd724645ca0ebe0e8c8ecfc01a7; exact Lab #119 run45942900094 SUCCESS at 13:05:01 Taipei. Add explicit LAB_MAY_JUNE_DRAW_PAGE:<1..77000> isolated PlatformPdfProbeService path; reuses draw-order role-pinned verified descriptor, exact page count, private request-derived result path, one-page bounded text (250000 chars), 50 distinct full10 tokens in original order with Unicode boundaries; malformed/partial/duplicate/over-budget HOLD. Terminal includes role/hash/page/tokens and global_not_win HOLD, staged until existing renderer/heartbeat cleanup and lease handoff. Three synthetic JVM tests; no local Android/Flutter execution or actual official page claim. Native path not yet exposed by Flutter UI or covered by durable Dart dispatch/reconciliation for this operation; do not invoke for UAT until those are wired. Next exact CI; then bind new draw request to durable fence and add role-pinned sorted full10 positive search plus same-session proof, UI and real-device gates. A #1560 SUCCESS, signed #1498 version guard HOLD. 20:15 Writer no repo read/write or commit, 2/4h both zero, 8h B one owner-direct at 12:57:15, A zero. Canonical A docs sync next A source/test. No production activation.

## HISTORICAL — 2026-11-27 12:56 Asia/Taipei | #50 exact May-June Oracle page-count contract

Owner-direct SOURCE+TEST parent 5bed5c53cd1ed66a483aaccf45f37054cc96e97b; exact Lab #118 run45915108754 SUCCESS at 08:17:23 Taipei. Native handoff regressions green. Actual Oracle inconsistency: probeValid allowed 1..100000 pages whereas accepted May-June role-bound renderer requires exactly 77000 per role. Reuse LabL1MayJuneOwnerAttestedBytePair.expectedPageCount for positive draw and sorted, and sorted negative; existing synthetic fixture updated to exact count and out-of-range page 77001; three JVM regression tests cover both-role and same-wrong-count positive, negative even with independent proof, pagesRead bounds and final-page positive. No weakening of source/hash/session/absence checks; no real PDF match or UAT, no local Android tests run, successor CI required. Next wire bounded draw-order page extraction and role-pinned sorted full10 positive into actual isolated Worker, no global negative without independently verified full coverage. A #1560 SUCCESS, Signed #1498 HOLD_VERSION_CODE_NOT_GREATER_THAN_OWNER_495; no version bypass. Before this repair 2h/4h both zero; 8h B one 08:09:45 owner-direct, A zero; 12:15 Writer zero source/test/commit. Canonical A docs sync next A source/test; no production activation.

## HISTORICAL — 2026-11-27 08:08 Asia/Taipei | #50 native terminal/lease handoff

Owner-direct SOURCE+TEST parent 33580c5441faf9924fbc689700393fab8ed25547; exact Lab #117 run45845491593 SUCCESS. Actual race: runProbe published complete before onStartCommand worker finally stopped/released its service-local lease; next Dart dispatch could be rejected and remain durably HOLD. Stage terminal payload (all terminal statuses), finish heartbeat/renderer/descriptor cleanup before publication; on cleanup exception suppress staged receipt. LabL1NativeProbeLease.finish serializes stop/latest startId, release and terminal publication against admission. Three focused JVM tests for ordering, concurrent admission exclusion, stop failure. Local Android/Flutter tests not run; successor CI required. This does not prove OS process exit, cross-instance OS lease or real PDF match. Preserve existing export close/JSONL verification and v1/v2 Dart fence. A #1560 exact SUCCESS; Signed #1498 job139897112528 fails HOLD_VERSION_CODE_NOT_GREATER_THAN_OWNER_495, do not bypass. 07:15 Writer zero delivery; 2/4/8h A/B zero commits before this owner-direct repair. Next actual bounded draw-order positive and sorted full10, independent negative coverage, resource/kill tests; no production activation or owner UAT. A canonical docs sync at next A source/test.

## HISTORICAL — 2026-11-26 23:04 Asia/Taipei | #50 restart terminal reconciliation

Owner-direct SOURCE+TEST parent e90b598d07a064433dbef717f2b2b62706afd98f; exact Lab #116 run45833286904 SUCCESS. Previously a UI crash after native renderer-close terminal publication but before marker removal left permanent HOLD. Add bounded startup read of exact v2 owner-open marker and request-derived private result JSON; only matching role/request/closed-renderer stage/77000/authority/global HOLD clears marker, retains terminal bytes. Missing, malformed, oversized, linked, wrong role/request, running/failure/process-exit remain HOLD; v1 export marker untouched. No automatic redispatch, pair verification restore, cross-process lease proof or match/UAT claim. Three focused tests added; local Flutter unavailable; new exact CI required. A #1560 run45816376145 attempt2 SUCCESS after targeted Maven429 rerun. 22:15 scheduled Writer zero source/test/commit; direct work not autonomous. Next native lease-release/terminal handoff check then bounded actual draw-order full10 positive and sorted search; no global negative until coverage evidence. Canonical A docs sync at next source/test; preserve Scheme C deferred and July/August cursor.

## HISTORICAL — 2026-11-26 21:50 Asia/Taipei | #50 shared durable owner-open fence

Owner-direct SOURCE+TEST parent 2b7d9eeeedbdbf4e0ed5033236448334d1d0336f; exact Lab #115 run45816274567 SUCCESS, prior analyzer issue closed. May-June owner-open previously set only an in-memory flag; restart or another platform probe could dispatch over an unresolved native worker. Reuse existing exclusive/flushed l1-native-inflight marker, add version 2 role/request record and strict renderer-closed terminal envelope check, preserve version 1 export behavior; every platform probe requires clear shared marker. Reserve before each owner-open dispatch and clear only matching complete role/77000/authority/HOLD receipt. Restart, timeout, malformed or wrong role/request keep durable HOLD; focused tests added for restart/cross-period rejection and invalid terminal. No automatic stale-marker recovery, cross-process OS lease proof, actual match, UAT or production activation claimed. New exact CI required; local Flutter unavailable. Next bounded safe terminal reconciliation after restart (no clearing on timeout alone), then actual matching. A #1560 release-AOT and API35 PASS; remaining native unit job dependency download HTTP 429, not a product failure. 21:15 Writer zero delivery. A canonical docs synchronize on next source/test commit; preserve July/August cursor and Scheme C deferred.

## HISTORICAL — 2026-11-26 20:03 Asia/Taipei | #50 Lab #114 analyzer repair

Owner-direct source lint fix, parent d14c2364b50a58a68f4d1b6578d7a7cbb072b63d. Exact Lab #114 run45755120445 job139691827233 failed Analyze at lib/issue13_cloud500_diag_main.dart:1048:18 (curly_braces_in_flow_control_structures). Wrap the mounted setState guard in braces; both role/77000-page checks and unresolved lock semantics unchanged. No local Flutter test execution; successor exact CI required. No matching/UAT/production activation claim; independent negative and worker lease/timeout recovery remain HOLD. Owner action NONE. Scheduled Writer 19:15 completed with zero code/test delivery; do not credit this direct repair as autonomous progress.

## HISTORICAL — 2026-11-26 12:20 Asia/Taipei | #50 isolated renderer source-contract repair

Exact Lab #113 run45754877416 FAIL before Gradle in source preflight: Python substring lookup for renderer = PdfRenderer(descriptor) no longer matched after nullable guard rewrite. Restore existing constructor shape; assign descriptor from role-specific if expression, return dup from snapshot use, no captured mutable assignment. Static source-order assertions locally evaluated in connector script (old preflight, request guard and new snapshot before constructor), no test weakening; Gradle/Flutter/device not run locally. Parent cb1972c7fc655b653bb97445b3dd8c7e14646182. Preserve isolated role/77000 pages/byte-only HOLD, no direct PDFium activation, no UAT. New exact CI required. A canonical documents reflect preceding B source commit; synchronize this successor on next A source/test commit, do not supersede A CI #1559 for docs-only. Prior CURRENT historical.

## HISTORICAL — 2026-11-26 12:20 Asia/Taipei | #50 isolated role-pinned Android PdfRenderer open

Owner-direct SOURCE+TEST parent 3a6315d459174e044b2ec063267d5eaa542ee9af, exact Lab #112 run45647605509 SUCCESS (JVM, Flutter, Analyze, APK, signer, permissions), Artifact15038303321 available; no independent ZIP CRC. Actual May-June UI now invokes isolated platform worker for both roles; worker rehashes full role-specific app-private file into existing unlinked snapshot, duplicates same FD to API35 PdfRenderer, requires 77000 pages, closes renderer before terminal complete, emits role/byte-only authority and global_not_win HOLD. No direct PDFium crash route. Strict role selector regression; bounded ten-minute polling and same-session unresolved lock, not durable cross-restart cancellation proof. Existing July-August paths/cursor unchanged; actual matching/negative coverage/device performance still HOLD, new exact CI pending, local tests not run. Owner 0.4.39 accepted; no new UAT until real matching and artifact verification. Next bounded isolated actual draw-order positive and sorted full10 search, then negative proof. Scheme C deferred. 12:15 Writer no source/test/comment on either lane; STALLED_ESCALATE remains until autonomous delivery.

## HISTORICAL — 2026-11-25 Asia/Taipei | #50 May-June dual-PDF intake UI + native byte preflight

Owner-direct SOURCE+TEST, parent a1e7ab3f982b71f5900303ebab5bd736c1bc821b; exact Lab #111 run45110806448 SUCCESS (native JVM, 46 Flutter, Analyze, APK/signer/permissions). Owner accepted Lab 0.4.39, 72 pages/18 batches/3600 tokens and cursor73; no repeat UAT. New actual Lab UI selects separate sorted/draw-order PDFs using existing FilePicker without loading full bytes into Dart memory, calls new native verifyLabOwnerPdfPair backed by existing pinned stream verifier. Canonical private files/cache paths and distinct files required, both streams closed; wrong role/hash/length/escape/duplicate HOLD. UI clears prior success on selection or verification, displays byte-only authority and explicit matching HOLD. JVM regression covers duplicate/escape/synthetic rejection; existing stream positive/negative tests preserved. No parser open or known crashing direct PDFium/production worker activation, no changes to July-August cursor/LKG. This is a source intake slice, not actual dual-PDF match, independent global negative, performance, or ready UAT. Successor exact CI pending, local tests not run. NEXT safe isolated verified FD/parser integration, real 5 positives/independent negative and bounded runtime. Scheme C production deferred. Owner no action until meaningful ready APK with download/steps.

## HISTORICAL — 2026-11-16 Asia/Taipei | #50 verified unlinked PDF snapshot → Pdfium descriptor SOURCE+TEST; exact-head CI REQUIRED

**Root cause fixed at a new, explicit Lab-only native entry point:** Previous `verifyStream()` returned only SHA/size metadata and then closed the stream; ordinary `openPdfiumSession()` independently reopened the caller pathname. New `LabL1VerifiedPdfSnapshot.openOwner()` enforces a role-specific Owner-attested May/June (115-05-06) byte size/SHA256, streams into an app-private temporary snapshot with bounded 64KiB buffer, fsyncs, opens the snapshot read-only, then unlinks its pathname before returning the descriptor. `openLabOwnerVerifiedPdfiumSession` duplicates that exact opened descriptor into PDFium (never reopens a mutable path). Existing legacy PDFium route and July/August LKG are unchanged. JVM negative cases cover source replacement after handoff, incorrect role digest, same-length tampering, truncation, escaped/missing source and invalid manifest; no PDFs or owner financial data are committed.

**Boundary:** This resolves mutable-path reopen TOCTOU **only for the new Lab entry point**, not all PDF readers, not in-place writes via previously leaked descriptors, and not cross-PDF full10 Oracle wiring. Isolated verified PDFium sessions remain diagnostic `LAB_OWNER_ATTESTED_BYTES_ONLY`; five true real Android full-10 positives, full 77,000-page sorted negative coverage, resource benchmarks, official host independent SHA, production Scheme C / Trusted signing / Owner acceptance / main merge all HOLD. Retain `L1_PERIOD_SOURCE_UNPINNED` outside the explicit Owner-attested diagnostic path. New exact-head Lab CI is REQUIRED; synthetic JVM checks must not be presented as device UAT.

### PRIOR CURRENT — 2026-11-15 Owner-attested byte pair SOURCE+TEST (historical)


**Dependency:** #49 CLOSED/completed by explicit Owner official-source attestation and dual full-byte local SHA, not independently downloaded HTTPS equivalence. #50 OPEN. New Lab-only `LabL1MayJuneOwnerAttestedBytePair.verifyOwnerPair(sortedStream, drawStream)` reads the **actual source bytes** under a fixed 64 KiB buffer, checks exact sizes (sorted 119,769,589; draw-order 146,461,156) and exact SHA256 (sorted `1efe4dcc5af410c9b5cfaf3ca605c2b8aea1e9259a4f16ebd8f8b9ea7110d0fe`, draw-order `bd80ee884233f7f38ad9004622d2bb004204f2dca50de373788e022c7018dba6`). It rejects role exchange, truncated/extra bytes, same-length tampering, missing/wrong declared evidence, stream failures and stalled zero reads. Eight focused synthetic JVM tests were independently compiled/run in an isolated Kotlin host; on the actual Owner-provided ZIP this same verifier completed both full PDF reads and matched the saved SHA256s with -Xmx128m. **This local evidence does not replace native Lab exact HEAD CI.**

**Safe boundary:** This only yields `LAB_OWNER_ATTESTED_BYTES_ONLY` diagnostics; an injected synthetic manifest cannot grant actual known-source verification. The readback token is not an immutable later file handle; no complete 77,000-page lexical-order/coverage proof, global NOT_WIN, new Android PSS/RSS/process exit, new Owner device UAT, formal cloud500 posting, Trusted signer or app merge is asserted. Existing default `L1_PERIOD_SOURCE_UNPINNED` remains fail-closed until a separate reviewed, tested runtime wiring decision. Official source identity in #49 is Owner-attested, NOT independently retrieved from MOF; neither full PDFs nor private tickets are committed.

**Next DoD:** exact-head Lab Kotlin/JVM/Flutter/standalone signed APK CI; then integrate real full10 positive checks with the verified source handle while preserving full-coverage negative HOLD. GitHub branch changed here is the separate Lab branch only; canonical PR45 Roadmap/Architecture docs are absent in this standalone Lab branch and must be synchronized on the next authorized PR45 SOURCE+TEST governance update. #50 requires an Issue comment for this specific commit and DoD.

---

## Lab 115-05-06 staged dual-PDF point-of-use custody — 2026-11-12 04:xx +08 | SOURCE+TEST, exact-head CI PENDING

**Confirmed defect:** capture-time full-byte SHA and fsync do not prove the staged PDF remained unchanged when a later dual-role diagnostic consumer opens it. `requireDistinctPair()` checked candidate metadata only, so post-capture same-length tampering, a swapped staged file or deletion was not rejected at that comparison boundary. **New Lab-only source:** `requireDistinctStagedPair()` first requires distinct sorted/draw-order roles and digests, then independently rehashes each complete on-disk candidate with 64 KiB memory, validates exact period/tier/role/SHA filename, canonical path, candidate authority, SHA format and byte count. Two focused Kotlin/JVM tests cover a valid distinct pair, same-length post-capture tampering, role/file swap and missing file, without altering Owner records. A standalone Kotlin syntax/positive-negative prototype passed; only exact-head GitHub native Gradle/JVM/Flutter/APK/permission/Lab-signer CI can validate this integrated commit.

**Safety/authority:** This is a diagnostic point-of-use readback, not an atomic immutable consumer handle, independent official HTTPS attestation, official source SHA pin, actual 500元 WIN/NOT_WIN, or formal release. `L1_PERIOD_SOURCE_UNPINNED`, 115-07-08 LKG/cursor73, private tickets, Scheme C fail-closed, C13/C17/C18, V25, full87k/global NOTWIN, Trusted Signed, Owner UAT and MERGE HOLD remain unchanged. Official sorted and draw-order 115-05-06 full bytes remain unavailable in this runtime; do not repeat the DNS-blocked bulk download. Next measurable DoD: exact-head Lab CI plus separately acquired complete official bytes/independent SHA for each role and verified real full10 cross-PDF positive; independent full-coverage negative remains HOLD.

## Lab May-June full-byte HTTPS staging custody — 2026-11-11 22:15+08 | SOURCE+TEST; exact-head CI PENDING

**Root cause:** Existing bounded official GET computed a SHA-256 but discarded the PDF bytes, preventing independent sorted/draw-order full10 inspection. **New Lab-only source:** `fetchOfficialToStaging()` retains the full official HTTPS response in an app-private temporary file with the existing 200 MB/30-minute limits; `auditResponseToStaging()` fsyncs, independently re-reads every byte/SHA and renames to period/tier/role/SHA without overwriting existing candidates. Failure deletes partial files. Four focused JVM tests cover distinct-role byte readback, incomplete/malformed cleanup, duplicate refusal and invalid directory. This is a staged diagnostic candidate only, NOT an independently authenticated official SHA pin or WIN/NOT_WIN oracle; May-June `L1_PERIOD_SOURCE_UNPINNED` remains HOLD.

**NEXT:** exact-head Native Gradle JVM including 16 focused provenance tests, Flutter 41+, Analyze0, standalone Lab APK, permission/signer/artifact. On a network-capable host acquire both official distinct full PDFs, verify each independent source SHA, then crosscheck a verified draw-order Cloud500 full10 in sorted PDF; independent full-coverage negative remains HOLD. Preserve Owner 72-page/cursor73 July-August LKG, private tickets, production Scheme C and signer.

## Lab May-June HTTPS bounded elapsed-time acquisition — 2026-11-11 21:15+08 | SOURCE+TEST; exact-head CI PENDING

**Fresh authority:** main `a8f1ad67671b93d9bbe52d5cf7599e2f308474b8`, PR45 OPEN/DRAFT `a65053a8acf74c794f2e457ad39e535e58884e32` with #1453 exact-head 3/3 SUCCESS (Analyze0, 2432 PASS/1 SKIP, API35 nine, ephemeral Release-AOT five; NOT Trusted Signed); Lab parent `70ab0c217287a17c4b3006ed6edaf05e7fad514c` #51 run 43019907631 SUCCESS, 41 Flutter tests, native Gradle, separate diagnostic APK and Lab signer. No official 115-05-06 PDF raw bytes or independently pinned SHA; `L1_PERIOD_SOURCE_UNPINNED` remains HOLD.

**Root cause and executable change:** The existing 200 MB stream byte cap, 32 consecutive empty-read guard and 30-second *per-socket-read* timeout do not limit aggregate transfer time: an adversarial or degraded HTTPS server can drip a nonzero chunk before each read timeout for arbitrarily long. `LabL1MayJuneOfficialStreamProvenance.auditResponse()` now uses a monotonic elapsed 30-minute deadline checked both before and after each blocking read; `fetchOfficial()` inherits the default monotonic clock without widening trust. Two focused deterministic JVM tests inject a fake monotonic clock to prove slow-trickle HOLD and timely complete-stream candidate behavior. No source URL, period/tier, SHA pin, owner ledger, July-August cursor/LKG, production release or trusted signer changed. Synthetic stream PASS is not independent official PDF acquisition or actual WIN/NOT_WIN.

**NEXT measurable DoD:** exact-head Lab native Gradle JVM including 12 focused provenance cases, Flutter 41+, Analyze0, separate APK, merged permission and Lab signer, artifact. If PASS, next official-source Gate needs both complete distinct HTTPS bodies with independent SHA256 and a draw-order positive full10 crosscheck; separately attested complete negative remains HOLD. Do not repeat failed DNS bulk downloads.

## Lab May-June official dual-PDF bounded HTTPS stream provenance — 2026-11-11 evening +08 | SOURCE+TEST; successor exact-head CI PENDING

**Scope / first real blocker:** Lab HEAD before this change `b9c18d34424f54dfa952875a139f9a5b1a2ce427`; PR45 B2.27 exact `a65053a8acf74c794f2e457ad39e535e58884e32` Flutter Android #1453 run 43010966392 independently verified 3/3 SUCCESS (Analyze0, 2432 PASS/1 SKIP, API35 9 JUnit, ephemeral Release-AOT five runtime markers; NOT Trusted9BA2 Signed). Two distinct 115-05-06 official Cloud-500 PDF GETs cannot be completed from this execution environment: DNS lookup of `invoice.etax.nat.gov.tw` failed (`NameResolutionError`), and the web fetch interface reports both PDF URLs inaccessible. No original PDF bytes, page counts, official SHA-256 pins, positive draw-order token or independent full-coverage negative were obtained. Do not repeat a futile bulk fetch or promote HTTP Content-Length to a byte pin.

**New Lab-only executable SOURCE+TEST:** `LabL1MayJuneOfficialStreamProvenance` introduces separate sorted/draw-order exact official HTTPS URLs, TLS platform validation, redirect rejection, identity response encoding, explicit HTTP 200 and PDF media type, 10-second connect/30-second socket timeouts, 200 MB per-PDF byte cap, 64 KiB bounded streaming SHA-256, 4 KiB PDF terminal trailer check, optional declared length agreement, response ETag/Last-Modified as *metadata only*, and explicit distinct-role/different-SHA pair verification. A stream failure, truncated body, malformed PDF envelope, role/URI swap, 302/403/429, gzip, oversized body or reused 115-07-08 SHA fails closed. The resulting evidence is `HTTPS_STREAM_CANDIDATE_NOT_OFFICIAL_PIN`, never an official publication pin, actual full-page PDF parsing or WIN/NOT_WIN authority. The stream core can be exercised without network; ten focused Kotlin/JVM synthetic positive/negative tests passed locally with Kotlin/JUnit-signature stubs. GitHub native Gradle, Flutter Analyze, APK/signer/permission evidence remain **PENDING for the new exact HEAD**, and local stubs do not substitute for them.

**Next independent DoD:** From an environment with working official HTTPS, stream **both** distinct GET bodies in full, record separate role/URI/period/tier/actual bytes/SHA-256/parserVersion and HTTP provenance, then independently cross-check the two official files before proposing May-June pin promotion. Preserve `LabL1PeriodSourceIdentity.requirePinned("115-05-06") == L1_PERIOD_SOURCE_UNPINNED` until independent source authority is established. The real positive requires a verified full 10-character Cloud-500 draw-order token located in the sorted PDF via direct full10 binary; the real negative needs separately attested full coverage. Do not touch July-August LKG/cursor73, Owner's 72-page/3600-number private evidence, Owner ledger, trusted signer, production Scheme C, or release. No additional Writer/PR.

## Lab May-June dual-official-PDF oracle contract — 2026-11-11 00:15+08 | SOURCE+TEST candidate, successor exact-head CI PENDING

**Fresh source/CI:** Lab #49 [run 42832888739](https://github.com/easonliu714/my_finance_app_public/actions/runs/42832888739) exact `2dc117c56a5fe72f21eba7e0a0e0c628c34a2d22` SUCCESS (native Gradle/JVM, 41 focused Flutter, Analyze0, standalone APK, least-privilege merged manifest, independent Lab signer). Formal PR45 #1442 [run 42806593204](https://github.com/easonliu714/my_finance_app_public/actions/runs/42806593204) exact `100050dd72dfc9e3d4dedb39213a3b80d6814c06` 3/3 SUCCESS but remains OPEN/DRAFT, not Trusted9BA2 Signed or Owner production. Owner Lab #39 two-window 72-page/18-batch/3,600-number private ZIP audit remains limited PASS; #36 share failure historical.

**New bounded SOURCE+TEST:** Add pure Lab-only `LabL1MayJuneDualPdfOracle` and ten synthetic Kotlin/JVM positive/negative/failure-injection regressions. Require distinct official `115-05-06` `cloud-500` source roles/URIs/bytes/SHA/parserVersion: draw-order `https://invoice.etax.nat.gov.tw/pdf/20260506_20260725124620_AI_D.pdf` is the independent positive token/page oracle, sorted `https://invoice.etax.nat.gov.tw/pdf/20260506_20260725124620_sorted_AI_D.pdf` is the direct full-10 binary query source. Verify both actual byte pins via injected independent verifier (default **reject**); positive requires the identical ten-character token in both valid pages. Negative requires a separate full-coverage, all-tokens-valid draw-order absence attestation and independent verifier (default **reject**); a single binary miss or partial pages is not an absence proof. Mismatched source, SHA, period, tier, parser, invalid/duplicate/unsorted page tokens, wrong returned page/token, missing proof and verifier exception all HOLD. Even passing synthetic contract returns `LAB_DIAGNOSTIC_ONLY`, never formal WIN/NOT_WIN.

**Independent official provenance HOLD:** The official [May-June Cloud-500 publication page](https://invoice.etax.nat.gov.tw/cloudLastNumber.html) lists both PDFs, but reported HTTP Content-Length values (~119,769,589 sorted / ~146,461,156 draw-order) are **unverified candidates**, not downloaded bytes, SHA256, PDF page-count, complete draw-order proof or real matched=true/false evidence. Both actual PDF SHA256 pins remain UNKNOWN, and `LabL1PeriodSourceIdentity.requirePinned("115-05-06")` MUST continue to throw `L1_PERIOD_SOURCE_UNPINNED`. No May-June Android oracle is enabled, no Owner private ticket is requested or published. The May-June 2026-11-05 prize-claim deadline has passed; this is historical algorithm validation only.

**No runtime integration:** This contract has no IO/network/SQLite/cursor/JSONL/LKG/official 07-08 source/production dependency. The July-August direct full-10 PDF binary remains PRIMARY; lazy prefix bounds remain diagnostic. Local kotlinc/JUnit-signature stub tests **10/10 PASS**; exact successor GitHub Gradle Native JVM/Flutter 41+/Analyze/APK/signer/permission artifact is **PENDING** and cannot inherit #49 PASS. Next: verify successor exact-head CI and first raw failure; independently obtain and hash both official PDFs before any real May-June positive/negative Android oracle. C500 Scheme C Release fail-closed, global NOT_WIN, native PSS/RSS/exit, Trusted Signed, Owner ledger and MERGE remain HOLD.

## Lab local-copy PDF envelope hardening — 2026-11-10 22:16+08 | SOURCE+TEST, exact-head CI PENDING

The existing two-copy candidate audit accepted two identical header-only files as a local PDF candidate because it checked only `%PDF-`. Add a bounded 4 KiB trailer ring buffer and require terminal `%%EOF` with ASCII whitespace only. Matching copies without the terminal marker, with non-whitespace after it, or with a marker only outside the last 4 KiB now fail closed as `L1_LOCAL_COPY_PDF_TRAILER_MISSING`. Synthetic tests cover both negative cases and a stream spanning the 4 KiB trailer capacity. No real PDF, private ticket, network, formal database, parser, cursor, manifest, or signer is touched. This is only an additional structural envelope check: it does not prove an official May-June source pin or authorize `requirePinned("115-05-06")`. Parent Lab #48 exact `b3a955a49bf7cb6f760551bcd07d495f4a075006` SUCCESS; successor must independently pass Native JVM, 41 focused Flutter, Analyze, APK, permissions and stable Lab signer.

## Lab local-copy source proof candidate — 2026-11-10 21:16+08 | SOURCE+TEST, not official pin

The official publication page links the **115-05-06 sorted Cloud-500** PDF at `https://invoice.etax.nat.gov.tw/pdf/20260506_20260725124620_sorted_AI_D.pdf`. The execution environment cannot independently fetch/hash its 119,769,589-byte HTTP-reported payload, so the **actual file SHA256 and stable independent HTTPS provenance remain HOLD**. HTTP-reported length is not a trusted pin.

New Lab-only `LabL1MayJuneLocalCopyAudit.auditLocalCopies` is a bounded **read-only local candidate proof**: two distinct app-private files, canonical path and same-file/hardlink rejection, exact period/tier/URI, streamed SHA256 and bytes, PDF magic, 200MB cap, and explicit refusal to reuse the July-August source SHA. It returns `LOCAL_COPIES_ONLY_NOT_OFFICIAL_PIN`, never enables `requirePinned("115-05-06")`, never downloads or reads Owner ledger, and never writes cursor/JSONL/LKG. Eight synthetic JVM regressions include positive local-copy agreement, wrong period/tier/URI, duplicate/hardlink, same-length corruption, truncation/bad header, path/symlink escape, byte budget and no-write contract. Local kotlinc with JUnit signature stubs: 8/8 PASS; exact-head GitHub Gradle/Flutter/Analyze/APK/Signer CI is required separately.

NEXT: obtain two independently sourced official May-June PDF copies/metadata, compute actual SHA twice, verify provenance and full-page layout before approving a May-June pin. Only after that add isolated period selection and private Owner matched=true/matched=false Android oracle. **No official May-June winning or nonwinning verdict yet.**

## Lab L1 period/source custody checkpoint — 2026-11-10 20:13+08

- **Exact-head Lab #46** [run 42809573739](https://github.com/easonliu714/my_finance_app_public/actions/runs/42809573739) on `9245984c3017d89e5a8f54155caa90e9391bc1e7` completed SUCCESS: Native Gradle/JVM including six sorted-page guard tests, 41 Flutter focused, Analyze 0, standalone APK, minimum permissions and fixed Lab signer. Artifact 13761788232. This is synthetic/test and build evidence, not official May-June PDF positive-oracle UAT.
- **Source discovery only:** The Ministry of Finance [cloud award publication page](https://invoice.etax.nat.gov.tw/cloudLastNumber.html) links the 115-05-06 sorted **500元** PDF at `https://invoice.etax.nat.gov.tw/pdf/20260506_20260725124620_sorted_AI_D.pdf`. The current execution environment cannot retrieve and independently hash the binary. Exact 115-05-06 bytes/SHA256, ETag and stable two-read pin remain **HOLD**; a reported content length is not a verified pin.
- New Lab-only `LabL1PeriodSourceIdentity` binds period, tier, source SHA, bytes and parser version. The existing 115-07-08 L1 native export explicitly resolves its already pinned identity before renderer preflight, and writes the period/tier from that identity. Selecting 115-05-06 currently throws `L1_PERIOD_SOURCE_UNPINNED`; it **cannot** reuse 115-07-08 source bytes, cursor, JSONL, cache or manifest. Six synthetic JVM positive/negative cases cover the period/tier/SHA fail-closed contract. No May-June UI, download, or official matched=true/matched=false claim is enabled.
- **Next:** Independently obtain official May-June 500元 sorted PDF bytes and SHA256 from the exact URI, confirm two stable reads/metadata and page contract; only then add period-specific isolated storage and positive/negative device oracle UI. Do not publish private Owner numbers or reuse the July-August source pin. Existing 115-07-08 direct full10 binary remains PRIMARY. Formal C500/Global NOT_WIN/Trusted Signed/Owner production remain HOLD.

## HISTORICAL — 2026-11-08 20:23 Asia/Taipei | Lab #35 focused+Native PASS, Analyze first failure repaired; successor CI PENDING

Exact Lab HEAD `a3ea2ca356e7e6c44475bf0b37ff29146e94154e` [#35](https://github.com/easonliu714/my_finance_app_public/actions/runs/42479633759) completed FAILURE **after** native Kotlin/JVM and all focused Flutter L1 bundle/search tests passed. The first remaining error was `flutter analyze` 10 `prefer_interpolation_to_compose_strings` infos in `lib/issue13_lab_search_result.dart` lines 112, 118, 143–152. This Lab-only CODE+TEST correction changes only string composition in `LabSearchResult.explanation` and `LabSearchResultCard.build` to Dart interpolation, preserving visible matched/nonmatched/HOLD semantics and exact source/period/page/elapsed metadata. Existing five positive/negative widget tests remain; positive test adds explicit source SHA, period/tier and candidate rendering checks. New exact-head Analyze/APK/signer/artifact must still PASS; no older artifact is valid for this head. Owner 36-page bounded PARTIAL PASS and independent 8-page/400-token JSONL audit are unchanged; full 87000 pages/global NOT_WIN, native PSS/RSS/exit, formal ledger, C13/C17/C18 and Trusted 9BA2 Signed remain HOLD. PR45/main/canonical CURRENT unchanged.

## HISTORICAL — 2026-11-08 20:16 Asia/Taipei | Lab #34 first true Flutter compile failure repaired, successor CI PENDING

Fresh-read Lab HEAD `644a7eccdb6153a3f62accbcf3c4fbacfd6b8416`, PR45 `cc2bb0aefe0965c81489090e63f0dbe070aae89f` OPEN/DRAFT, main `a8f1ad67671b93d9bbe52d5cf7599e2f308474b8`. Lab #32 [42470926168](https://github.com/easonliu714/my_finance_app_public/actions/runs/42470926168) failed at native Gradle dependency HTTP 504, not source. Lab #33 was superseded/cancelled. Lab #34 [42475345617](https://github.com/easonliu714/my_finance_app_public/actions/runs/42475345617) completed FAILURE on exact `644a7ecc`: native Kotlin/JVM passed, search-result widget tests passed, but focused bundle test could not load: `lib/issue13_lab_l1_evidence_bundle.dart:22:18` ambiguous `Sha256` exported by `archive_io` and `cryptography`. Smallest Lab-only CODE+TEST repair explicitly qualifies `cryptography.Sha256` in the streaming `_sha` helper, preserving the archive encoder and all fail-closed guards. Positive ZIP regression independently compares manifest JSONL SHA against hashed original file bytes. Successor exact-head Kotlin/JVM, focused tests, Analyze, APK, stable Lab signer and artifact **PENDING**; parent #31 is not successor authority. Owner bounded 36-page physical PASS and two independently audited JSONLs (8 pages/400 tokens) remain historical partial evidence; missing pages 5–32 independent audit, native PSS/RSS/exit, 87000-page completeness and global NOT_WIN remain HOLD. No production ledger, PR45, main, official PDF or trusted 9BA2 signing change.

# Issue #13 Cloud-500 PDF Diagnostic Lab

## Lab diagnostic engineering checkpoint — 2026-11-10 Asia/Taipei | Exact ten-character sampled-page guard and two-period synthetic contract

The owner approved retaining direct full-ten-character binary PDF search as the primary diagnostic engine, with lazy prefix bounds only as an optional measured accelerator. This SOURCE+TEST patch routes the native sampled-page extractor through `LabL1SortedPageGuard`: an invalid candidate, fewer/more than 50 tokens, duplicate tokens or malformed embedded text produces a typed error/HOLD rather than a silent false nonmatch. Original L1 streaming JSONL, cursor, renderer lifetime and production app are unchanged.

New focused JVM regression fixtures explicitly cover both `115-05-06` and `115-07-08` synthetic page cases for exact positive and negative ten-character matches, cross-period isolation, 49/51-token gaps, duplicates, embedded garbage and invalid input. **These are synthetic cases, not a claim that May–June real official Cloud-500 winners were already tested.** For a genuine `115-05-06` Cloud-500 positive/negative oracle, first independently pin the corresponding official sorted PDF URI, bytes and SHA256 and select the correct period-specific source/cache. A publicly documented million-dollar winner is a different tier and must not be treated as a Cloud-500 positive. User-provided known-winning candidates remain private and may be checked only in the isolated Lab after official source matching. Pending official source proof, Android positive/negative evidence, exact-head CI, full-page completeness, native RSS/PSS and exit, formal `NOT_WIN`, Trusted9BA2 and production integration are HOLD.


## Owner 18:18 native search + diagnostic result UX correction — 2026-11-08

Owner physical Lab #31 (0.4.31+900031, exact cbaad08) produced a 398-line
debug log: 18:18:08–18:18:16 local-pinned official cloud-500 PDF binary search
for CR30912111 sampled 17 pages in 6612 ms, native PID 8016,
status=complete, matched=false, matched_page=0, ACTION_OK, no crash.
This is **only a nonmatch in this specified PDF**; not all 87000 pages
independently extracted, not other tiers, not global NOT_WIN, and no formal
ledger write. External viewer ACTION_OK is dispatch-only; Open Only returned
87000 pages. Original Owner logs/PDF/JSONL are not published in the repository.

Root UX defect: _platformBinarySearch only wrote Debug Log, while _run
overwrote completion with generic “完成”. This Lab-only SOURCE+TEST change
introduces a visible result card with mode=DIAGNOSTIC_ONLY, period,
locally pinned source SHA, candidate, sampled pages/page count and elapsed.
Positive match explicitly says not formal winning/posting; nonmatch explicitly
disclaims other tiers and NOT_WIN. Failure, timeout, invalid candidate,
wrong source/period/tier or malformed native result fail closed to HOLD.
Flutter widget regressions cover matched/nonmatched/invalid/timeout/other
tier. No production ledger, PR45 or signer change.

Lab #32 exact d12888b9 CI 42470926168 failed in Gradle native preflight
before Flutter tests/APK: dependency download kotlin-compiler-embeddable-2.4.0.jar
received upstream HTTP 504 (GitHub JetBrains release), **not** a Kotlin source
compiler diagnostic. New HEAD CI must independently pass native JVM, all
focused tests, Analyze, APK, fixed Lab signer and artifact; parent Lab #31
cannot be used as evidence. Official full-page and global NOT_WIN remain HOLD.


## Owner Android official-source partial checkpoint — 2026-11-08 18:00–18:07 Asia/Taipei

**Evidence authority and limits:** Owner physical Android Lab `0.4.31+900031`,
`com.easonliu.cloud500diag`, SDK37, exact Lab HEAD
`cbaad08aa3709d098951797a841a98b43aa2c912`. Lab #31
[42441386432](https://github.com/easonliu714/my_finance_app_public/actions/runs/42441386432)
was exact-head CI SUCCESS; the Owner runtime evidence is separate and newer.
Dart/Native Debug Log: 292 lines, SHA-256
`fc875c7fbc62a9134e02659579f4e9abc0337f5b1225f79969f1a0be4ec07082`.
Official publication page and sorted PDF returned HTTP 200. Owner Lab recorded
135200798 bytes and local per-batch SHA-256
`f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571`;
the original 135 MB PDF was **not** supplied for independent rehash.

One isolated native PID 8016 produced nine `PLATFORM_RENDERER_OPEN_OK` events
and `L1_SOURCE_PREFLIGHT_PASS`, `LOCAL_VALIDATE_PASS`,
`PLATFORM_PROBE_COMPLETE`, `L1_PARTIAL_BATCH_CAPTURED`.
Owner completed pages 1–4 plus eight four-page batches 5–36:
**36/87000**, `next_page=37`, `cursor_reached_end=false`,
without `ACTION_ERROR` or `FAILED` in the supplied run.

Two actual JSONL files were independently parsed and strictly checked:
- `l1-pages-1-1794132287536630.jsonl`, SHA-256
  `2dcbdfba8c36fa88cc47937c9ffd9e2bec65a7e879c1c88be7d60b8423f5d254`,
  pages 1–4, 200 tokens.
- `l1-pages-33-1794132379505428.jsonl`, SHA-256
  `945ce06f7958301fd768fdff3da5f38d1418b3abd06bc86bd498f8e423e1707c`,
  pages 33–36, 200 tokens.

Both files had 50 tokens/page, no duplicates, ordered tokens, zero duplicate
JSON keys, and matching 87000 page count, period/tier, Android renderer and
source digest. **The seven intermediate JSONL files for pages 5–32 were not
provided for independent audit.** Do not extrapolate those two samples to an
independently verified 36-page chain.

Gate classification:
- `OWNER_DEVICE_LAB_BOUNDED_36_PAGE_POSITIVE=PASS`
- `OFFICIAL_SOURCE_RUNTIME_PIN_MATCH=PASS_BY_LAB_LOG`
- `TWO_JSONL_INDEPENDENT_STRUCTURE=PASS`
- `LAB_L1_OFFICIAL_FULL_PAGE=HOLD`; `GLOBAL_NOT_WIN=HOLD`
- `NATIVE_PSS_RSS_AND_PROCESS_EXIT=UNKNOWN` (nine opens on one PID do not
  establish process exit; JVM heap is not native RSS/PSS)
- Native close-before-terminal remains source/JVM synthetic evidence, not
  physical close-event tracing or injected-close-failure device evidence.
- C13/C17/C18, PR45 formal posting, Trusted 9BA2 Signed, production Owner
  installed/device, and MERGE_READY remain HOLD. No formal finance SQLite,
  NT$700 posting, or accounting data was touched.

## Bounded multi-batch evidence share — Lab SOURCE+TEST candidate, CI pending

A Lab-only explicit share action packages **up to 12 complete four-page
JSONL batches**, the Lab Dart/Native debug logs, and a SHA-256 manifest into
one streaming ZIP. It checks the full retained sequence from page 1 through
the durable cursor (the current 1–36 chain fits), exact native JSONL metadata,
one file per batch start, missing/overlapping/partial files, symlink escape,
a pending native dispatch fence, 48 MB JSONL, 2 MB logs and 64 MiB ZIP
limits. It rehashes source files after ZIP creation and never includes the
135 MB official PDF or any production finance database. One fixed output ZIP
prevents accumulating unlimited share copies. Errors do not advance cursor
or delete native JSONL. The owner must explicitly tap Share; no automatic
upload or background network transfer occurs.

The manifest marks `independent_token_and_source_audit=PENDING`,
`native_pss_rss_and_process_exit=UNKNOWN`,
`official_full_page_evidence=HOLD`, `global_not_win=HOLD` and
`production_authority=HOLD`. The archive contains the Lab logs, which may
include a manually entered invoice candidate; share only through a trusted
destination. It does not attest original PDF bytes, independently audit all
tokens, or instrument native PSS/exit. Focused positive and fail-closed
regressions are wired into the same-head Lab CI, **not yet PASS**.

**NEXT_DoD:** exact-head Flutter focused tests, Analyze, native JVM, Lab APK,
fixed signer and artifact all PASS; then Owner may use the new standalone Lab
version to share one 1–36 evidence bundle. Independent archive/manifest/JSONL
audit and separate native PSS/RSS/process-exit instrumentation precede any
broader page-coverage claim. Do not request thousands of manual batches or
declare full 87000-page/global NOT_WIN authority.

Standalone Android diagnostic branch for the 115-07-08 cloud-exclusive NT$500
official sorted PDF. This lab is intentionally separated from production PR #45.

## Exact source contract

- period: `115-07-08`
- expected bytes: `135200798`
- expected SHA-256:
  `f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571`
- source URL is resolved at runtime from the official MOF
  `cloudNowNumber.html` publication surface; the lab rejects any non-official
  or non-sorted cloud-500 artifact.

## Test modes

1. Download/validate the exact official PDF into the lab app's own Application
   Support directory. Subsequent runs reuse the validated local copy.
2. Dispatch the same file to an installed Android PDF viewer through FileProvider.
3. Run only native PDFium `newDocument -> pageCount`.
4. Enter any invoice number and run:
   - direct in-process PDFium binary search with page-by-page debug evidence;
   - the production isolated-worker candidate path for comparison.

Both Dart and native code write persistent timestamped diagnostics. Native
evidence includes PID, thread, JVM heap, file bytes, PDFium open begin/end,
page open, text extraction, elapsed time, and stack traces on caught failures.
The Dart log records download SHA/bytes, binary-search bounds/decisions,
page token first/last values, result pages, worker stages and progress.

This branch is a diagnostic lab only. It is not release authority and must not
be merged into production without a separate reviewed successor decision.


## v3 isolated open probe

Owner v2 evidence proved that the exact 135,200,798-byte PDF opens in the
Android system viewer, while pdfiumandroid 1.0.35 terminates the app process
inside `PdfiumCore.newDocument()` before any Java/Kotlin exception is returned.

v3 therefore:
- upgrades only the Lab to stable `io.legere:pdfiumandroid:2.0.1`;
- runs Gate 3 in `:pdfium_open_probe`, never in the Lab UI process;
- emits a 2-second heartbeat while native document-open is in progress;
- if heartbeat stops, the UI queries Android `ApplicationExitInfo` and records
  process running state, exit reason/status, importance, PSS/RSS, timestamp and
  description when the platform exposes them.

Production PR #45 remains frozen; this dependency change is diagnostic-only.


## Stable overwrite-install signing

Beginning with Lab v3, the standalone package uses a fixed diagnostic-only
signing certificate and monotonically increasing Lab versionCode. This is
deliberately separate from production signing authority.

Android requires both the same applicationId and signer for an in-place update.
The earlier v2 APK used an ephemeral CI debug key, so **one final uninstall is
required when moving from v2 to the first stable-signed Lab build**. After that
transition, future Lab APKs can be installed over the existing Lab and preserve
the downloaded official PDF, cache and debug logs.

Stable Lab signer SHA-256:
`51c7fc93ef3d2a04bcd993e6e716b37949efdb74be9af7f48689cfc7ff5c3c53`


## v4 owner-driven platform renderer experiment

Owner v3 evidence is now CLOSED for third-party pdfiumandroid: the isolated
`:pdfium_open_probe` process reported Android ApplicationExitInfo
`reason=5`, `description=crash`, after two successful heartbeats inside
`PdfiumCore.newDocument()`. Direct Gate 4A reproduced the same process death
when the call was made in the Lab UI process.

v4 therefore prevents the owner from re-running the known crashing third-party
path and adds an isolated Android platform
`android.graphics.pdf.PdfRenderer` probe. On API 35+ it uses
`PdfRenderer.Page.getTextContents()` to extract visible text and perform the
same sorted-PDF binary search for an owner-entered invoice number.

The top authority card reads the installed APK versionName/versionCode/package
at runtime via package_info_plus. Exact branch/head/backend are injected by CI
through dart-define. The Lab applicationId and fixed diagnostic signer remain
unchanged, so v4 must overwrite-install on v3 and preserve the 135 MB PDF and
persistent logs.

Critical native log checkpoints use append + flush + fsync before returning,
maximizing survival of the last BEGIN/heartbeat record if a native process
terminates.


## L0 read-only source crosswalk (evidence only)

A Lab-only Python tool and five focused positive/negative tests compare the
current production PR45 ref with this Lab's exact source commit. The JSON
records version, PDFium/PDFBox versions, SDK, isolated Android process names,
source-file SHA-256, independent diagnostic applicationId and public signer
fingerprint. A moving PR45 ref during fetch is rejected. The existing Lab
diagnostic APK artifact carries the crosswalk JSON only after build gates pass.

L0_CROSSWALK_CAPTURED is NOT L0 runtime PASS. Lab 4.20.18+476 and PR45
4.20.37+495 use different PDF engines/dependencies and IPC routes.
Production generated-host applicationId and effective signer are explicitly
unverified; official PDF and Android runtime are not revalidated. Production
integration, C13/C17/C18, signed upgrade and Owner device all remain HOLD.
No financial data, release signing secrets, production code or main branch
are modified. The PR45 canonical CURRENT documents require reconciliation
in a subsequent PR45-only Writer round; this round writes Lab only.


## L1 offline official PDF evidence auditor — partial CODE+TEST, not L1 PASS

The Lab-only `tools/issue13_lab_l1_official_pdf_audit.py` is a read-only
fail-closed audit of **one exact official PDF** (115-07-08, cloud-500,
135200798 bytes, SHA256
`f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571`)
and a future Android API35 `PdfRenderer` full-page text JSONL export.
It streams the PDF in 1 MiB chunks; it never uploads or writes the source.
For each JSONL line the exact schema is:
`{"page":1,"page_count":N,"pdf_sha256":"<exact official digest>","engine":"android.graphics.pdf.PdfRenderer","period":"115-07-08","tier":"cloud-500","text":"<raw extracted page text>"}`.
Every page 1..N must be present in order, with identical count and scope,
canonical ASCII two-letter/eight-digit tokens, no Unicode compatibility
ambiguity, no duplicate tokens and monotonic page ranges. A mismatch, empty
page, malformed JSON, duplicate JSON key, missing page, or source hash drift
is HOLD. **Page text provenance is not independently attested by JSONL
alone**: even a structural audit PASS leaves extraction completeness,
official publication period/tier provenance, global NOT_WIN, production
integration, C13/C17/C18 and Owner device HOLD.

Offline use after an independently authorized local full-page export:
`python3 tools/issue13_lab_l1_official_pdf_audit.py --official-pdf <local-official.pdf> --pages-jsonl <local-pages.jsonl> --output <local-audit.json>`.
A nonzero exit 49 is a HOLD, not a negative prize result. No official PDF
or native full-page JSONL is available in public CI, so the workflow runs
**12 synthetic positive/negative contract tests only**; this must never be
reported as official L1 source/runtime PASS. The native API35 full-page
bounded export and true 77k/87k official-source completeness remain the next
separate implementation/evidence gates. Do not send real financial data.


## L1 bounded native page-batch export — CODE+TEST, runtime HOLD

The existing isolated `:platform_pdf_probe` API35 service now supports a
Lab-only `LAB_L1_EXPORT:<first>` request. It verifies the exact 135200798-byte
PDF and SHA256 with 1 MiB streaming buffers, then extracts **at most four
consecutive pages** using Android PdfRenderer. Per-page text is limited to
250000 characters / 1 MB JSONL, and each batch to 4 MB. The output is
flushed, fsynced and atomically renamed; incomplete `.part` files are
deleted. The Lab UI persists a next-page cursor only after native completion
and offers sharing the last partial JSONL. Eight new negative/positive batch
contract tests run in Lab CI; the APK build compiles the native service.


The batch is not complete-PDF evidence. Native PdfRenderer may allocate
internally before the post-extraction limit, so an isolated process crash is
still possible. No public CI has the exact official PDF or Android API35
full-page runtime export. A missing batch, crash, token ambiguity, order drift,
or incomplete coverage keeps official L1, global NOT_WIN, production
integration, C13/C17/C18 and Owner UAT on HOLD. PR45 and main are untouched.


## L1 multi-batch chain audit — fail-closed structural convergence

The existing API35 native export produces at most four pages per JSONL batch.
A new **Lab-only** streaming chain auditor accepts a separate directory of
unmodified native `l1-pages-START-REQUEST.jsonl` files and the exact official
PDF. It verifies PDF bytes/SHA before page processing, rejects missing or
overlapping batches, inconsistent page counts, incomplete nonterminal batches,
malformed/oversized JSONL, duplicate keys, untrusted entries, Unicode token
ambiguity, within-page inversions, cross-page inversions and duplicate tokens.
Each batch remains capped at 4 MB / four pages, each line at 1 MB; no full PDF
or page-text corpus is loaded into memory. Synthetic tests exercise the chain.

```bash
python3 tools/issue13_lab_l1_batch_chain_audit.py \
  --official-pdf /path/to/verified-official.pdf \
  --batch-dir /path/to/native-jsonl-only-directory \
  --output /path/outside-batch-directory/l1-chain-report.json
```

**Scope:** CI synthetic chain tests are not an official-source or Android
runtime PASS. Even a complete native JSONL chain is only structural evidence:
renderer extraction completeness and publication period/tier remain
UNATTESTED, global NOT_WIN and production integration remain HOLD. This
change does not request finance records, run the 135 MB PDF in CI, alter
production PR45, or authorize a signed release.


## L1 native cursor recovery and JSONL structural preflight (synthetic only)

The Android Lab UI now validates each completed app-private JSONL batch
before moving its durable cursor: exact official SHA metadata, period/tier,
engine, sequential pages, complete four-page-or-terminal coverage, stable
page count, bounded bytes and text, and no symlink/path escape. A native
batch finalized before UI crash is recovered once rather than re-exported.
Duplicate starts, partial output and metadata drift HOLD. Cursor updates
use a flushed same-directory temporary file and atomic rename.

Existing Lab CI runs new Flutter regressions. This is LAB_CODE_TEST, not
actual official PDF page extraction or renderer completeness evidence.
L1 official/L2–L4/global NOT_WIN/production release/Owner UAT remain HOLD.

## L1 native source custody before PdfRenderer — pre-renderer CODE+TEST

The isolated Android API35 L1 export now validates the app-private official
PDF's canonical path, exact 135200798-byte length and streaming SHA-256
**before** constructing PdfRenderer. Invalid start/request identifiers and
out-of-scope JSONL output paths also fail before renderer construction.
This reduces exposure to unverified PDF input and avoids opening native
renderer state for a source that cannot satisfy the pinned official contract.
It does not eliminate native PdfRenderer OOM or prove a concurrent file cannot
change between verification and renderer open; no global NOT_WIN authority.

Six JVM unit regressions exercise valid bytes/hash, wrong length, wrong SHA,
same-length modification, outside-root path and symlink escape. Lab CI also
enforces pre-renderer call ordering and compiles the plugin via Gradle.
These use tiny synthetic files: they are not the official 135 MB PDF,
not Android API35 full-page runtime extraction and not L1 official PASS.
PR45, production signing, installed Owner data and main are unchanged.


## L1 persistent native in-flight dispatch custody — CODE+TEST, official HOLD

A two-minute Dart timeout does not prove the isolated Android PdfRenderer
process exited. An app restart could previously forget an unresolved native
request and redispatch the same pages, risking concurrent native memory use
and duplicate JSONL. The Lab now creates an exclusive, flushed, app-private
`l1-native-inflight.json` marker immediately before native L1 dispatch,
binding exact first page, numeric request ID and pinned official PDF SHA.
Timeout, crash, malformed/symlinked marker, identity mismatch or unknown
process outcome remain HOLD across restarts. No automatic retry or cleanup.

Only a terminal native success plus strict verified JSONL can release the
marker, before cursor save. A crash after release can use the existing
finalized-batch recovery. Stranded markers require independent process-exit
and evidence review before manual clearance. Five synthetic Flutter tests
cover exclusive admission, restart HOLD, mismatch, torn/symlinked markers
and terminal release. No actual 135200798-byte official PDF Android run,
77k+87k completeness, Unicode/period/tier or global NOT_WIN is attested.
L1 official/L2-L4/C13/C17/C18/Owner/Trusted Signed remain HOLD.


## L1 renderer-close-before-terminal custody — native CODE+TEST, official HOLD

Native L1 previously published `status=complete` after JSONL fsync/rename
but **before** closing Android `PdfRenderer` in `finally`. The Dart
dispatch fence could then be cleared while the prior native renderer still
held resources. The Lab now closes the renderer and descriptor before
publishing terminal success. If close throws, the native failure path runs
and the durable Dart fence remains unresolved; no new batch is dispatched.
The heartbeat is stopped before the final complete snapshot.

Two native JVM regressions verify close-before-success ordering and
fail-closed behavior when resource closure throws. Existing cursor,
bounded-run, native preflight, and signer gates remain required.
This does not prove isolated-process exit, official 135200798-byte PDF
Android full-page extraction, renderer text completeness, global NOT_WIN,
Owner installation, or production authorization. L1 official/L2-L4 HOLD.

## L1 isolated native PSS/RSS sampling — SOURCE+TEST, device evidence HOLD

The isolated Android platform PDF worker now samples `Debug.MemoryInfo.totalPss`
and `/proc/self/status VmRSS` in kB alongside bounded native log events.
Unavailable, malformed, zero or overflowed readings are recorded as UNKNOWN,
not a fabricated zero or PASS. A `L1_RENDERER_CLOSED_BEFORE_TERMINAL` event
is logged after resource closure but before terminal success publication.
Three pure JVM regressions cover valid RSS, malformed/missing/overflow RSS,
and mandatory `native_process_exit=UNKNOWN` despite observed PSS/RSS.

This is diagnostic instrumentation only. The measurements are per-process
snapshots, not peak native memory, not `ApplicationExitInfo` process-exit
proof, and not proof of full 87,000-page extraction or global NOT_WIN.
Exact-head Lab CI, Android Owner memory samples and independently confirmed
process exit remain pending. Production PR45, signing authority, Owner data,
formal app version, and canonical project governance are unchanged.


### V3 draw-page dispatch custody

Shared exclusive marker binds operation, role, page, request and source SHA. Recovery requires matching closed-worker terminal, exactly 50 distinct full10 tokens and global HOLD. Negative regression covers missing/mismatched terminal. UI dispatch wiring and physical PDF validation remain separate HOLD gates; CI pending.


### G6 native bridge complete-page contract regression repair

CI #130 exposed stale single-token positive fixtures after the Oracle required exactly 50 distinct full10 tokens. Align bridge admission with that contract and use complete synthetic fixtures; reject 1, 2, 49 and 51 tokens for either role. Successor CI required; synthetic tests do not establish native point-of-use custody, real PDF evidence, Owner UAT or production authority. All remain HOLD.


## 2026-12-13 OWNER_DIRECT — #50 bounded 115-05-06 sorted structural audit
The existing offline JSONL audit default remains legacy 115-07-08. Explicit `--owner-may-june-sorted` binds the #49 exact sorted role (119769589 bytes, SHA256 1efe4dcc5af410c9b5cfaf3ca605c2b8aea1e9259a4f16ebd8f8b9ea7110d0fe), fixes 77000 pages and 50 canonical unique sorted tokens per page, rejects scope/count/order mismatches and uses only page-local tokens plus prior maximum rather than retaining a global identifier set. Wrong role hash remains rejected. JSONL extraction completeness is UNATTESTED; independent HTTPS parity NOT_VERIFIED; global NOT_WIN, actual Android process/device and production integration remain HOLD. This is host evidence preparation, not a new PDF export route, actual source execution or release authorization. Synthetic tests authored; successor exact CI required.


## 2026-12-13 — #50 bounded batch intake fail-closed successor (Owner-direct)

Exact predecessor `246125623d6079ead8b5f90e5e23ec21f771d161` CI #152 run 49104161614 SUCCESS; artifact 16672551763 active at read, CI ZIP digest sha256:8aa74dda211cbc0dbff2fa8a4ce9bf55cceee50aea2c82ab45ee0774b79bf9fe; independent bytes NOT_VERIFIED this round. Cap filename page digits before integer conversion, enforce actual bytes read (not only pre-read stat), convert deep JSON recursion into controlled HOLD. Three synthetic regressions authored, exact successor CI required. No real PDF or native May-June export, extraction/negative/device/production remain HOLD.


CI #153 exact `d46268066b81d369db0cdda746ed0ce16329d1e8` run 49123777597 FAILED, job 151110796472 step 4. Python decoded 2,000 nested arrays before rejecting schema, contrary to the fixture's assumed recursion limit. Successor checks the flat scalar-object contract before JSON decoding, including nested objects/arrays and quoted bracket/escape positive regression. Retains defensive RecursionError handling, no test relaxation, no source/negative/device authority. New exact CI required.


## 2026-12-14 — Full JSONL decoder parity (Owner-direct)

CI154 exact predecessor aef86a96f5ceb98b948b012287d81beb4d43b902 SUCCESS; Lab signer/permissions and upload succeeded, artifact16679929356 active at read; ZIP digest CI-reported sha256:c8649ef036eb848c2ed73e8f6e89173de4b7ffd34bb8444d289ccd592de71f8e, independent bytes NOT_VERIFIED. The standalone full-file JSONL path previously lacked the batch chain's pre-decode flat-object guard. Shared guard now rejects nested structures before decoding in both paths, with separate stable error codes and preserved quoted content. Two synthetic regressions authored, successor CI required. Actual PDF/native/negative/device/production HOLD.


## 2026-12-14 — Legacy scope bounded uniqueness and hash binding (Owner-direct 19:59)

Exact predecessor 6c37ada53f5b782e4c24a94c7547a68e4892cfdc CI155 run49212301388 SUCCESS, job151394578585, Lab signer/permissions and upload passed; artifact16717786267 active, CI-reported ZIP digest sha256:27d28f348bbd63b834346bf7f0b65c5e464017e32bef988966f900f8fb53fdee, independent bytes NOT_VERIFIED. Legacy 115-07-08 full audit now uses the same bounded monotonic uniqueness proof as Owner scope, without retaining all tokens; equal boundary fails duplicate, backward order (including earlier duplicate) fails order. Both scopes reject explicit noncanonical SHA overrides. Three synthetic regressions authored; successor CI pending. No extraction, negative verdict, production or device authority.


## 2026-12-14 23:28 — Fail early on declared page-count overrun

Exact predecessor fca068122608e73bddb74275cf813f2f5696e59f CI156 run49281411273 SUCCESS job151624896792; Lab signer/permissions/upload passed, artifact16750525010 active, CI ZIP digest sha256:972660500a6e06b947371227e8b0b540c9aa535b25d7d76c8c85a3e7dd62ba9e, independent bytes NOT_VERIFIED. The streaming full audit now rejects page > declared page_count immediately before token processing; a generator regression ensures remaining untrusted rows are not consumed. Successor CI pending. No extraction, global negative, production or device authority.


## 2026-12-15 12:21 — Full JSONL encoded-byte budget

Exact predecessor 27ae05edda9319cfa31e32303abe4ff1a74d789d CI157 run49322525500 SUCCESS job151769453212; Lab signer/permissions/upload PASS, artifact16773433467 active at read, CI ZIP digest sha256:6972e08cf8fc0acc5e506ff4dfc4b7c9888f75c16aea5694960b190735c3bb00, independent bytes NOT_VERIFIED. Full-file JSONL now enforces its 2,100,000 limit on encoded bytes before UTF-8 decode, not on decoded characters; invalid UTF-8 has a stable controlled HOLD. Two synthetic regressions authored. This intentionally tightens the full-file limit; native batch limit unchanged. Actual source pair/device/extraction/global NOT_WIN/production HOLD.


## 2026-12-15 21:55 — Batch chain terminal coverage fence

Exact predecessor d71d3cac1775b7dbed0261f9380f89c514b5c9ed CI158 run49462576385 SUCCESS job152263027924; Lab signer/permissions/upload PASS, active artifact16844001189, CI ZIP digest sha256:b23af252e58281af6ee07b2b7fe6f70ea36077ad5ea62068bde119690891aae1, independent bytes NOT_VERIFIED. Reject a contiguous extra batch after the declared final page before opening it; regression spies on batch reads and verifies retained evidence is not removed. Successor TEST/CI pending; actual source pair/native extraction/global NOT_WIN/production/device HOLD.
