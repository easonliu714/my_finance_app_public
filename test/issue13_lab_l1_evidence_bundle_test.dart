import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:cryptography/cryptography.dart' as cryptography;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_finance_app/issue13_cloud500_diag_main.dart';
import 'package:my_finance_app/issue13_lab_dual_positive_action.dart';
import 'package:my_finance_app/issue13_lab_l1_evidence_bundle.dart';

const head = 'cbaad08aa3709d098951797a841a98b43aa2c912';

Map<String, Object> row(int page) => <String, Object>{
  'page': page,
  'page_count': 87000,
  'pdf_sha256': LabL1EvidenceBundle.officialSha256,
  'engine': 'android.graphics.pdf.PdfRenderer',
  'period': '115-07-08',
  'tier': 'cloud-500',
  'text': 'AB${page.toString().padLeft(8, '0')}',
};

void main() {
  late Directory root;
  late Directory lab;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('l1-bundle-');
    lab = Directory('${root.path}/issue13_cloud500_diag');
    await lab.create();
    await File('${lab.path}/issue13_cloud500_diag.log')
        .writeAsString('DART LAB L1 SOURCE PREFLIGHT PASS\n', flush: true);
    await File('${root.path}/issue13_cloud500_diag_native.log')
        .writeAsString('NATIVE PLATFORM_RENDERER_OPEN_OK\n', flush: true);
  });
  tearDown(() async => root.delete(recursive: true));

  Future<void> batch(int first, {String id = '123456'}) async {
    final file = File('${lab.path}/l1-pages-$first-$id.jsonl');
    await file.writeAsString(
      '${[for (var p = first; p < first + 4; p++) jsonEncode(row(p))].join('\n')}\n',
      flush: true,
    );
  }

  Future<void> prepare(int n) async {
    for (var i = 0; i < n; i++) {
      await batch(1 + i * 4);
    }
    await File('${lab.path}/l1-next-page.txt')
        .writeAsString('${1 + n * 4}\n', flush: true);
  }

  Future<void> hold() async {
    await expectLater(
      LabL1EvidenceBundle.create(lab: lab, labHead: head),
      throwsStateError,
    );
    expect(await File('${lab.path}/l1-evidence-share.zip').exists(), isFalse);
  }

  test('nine batches produce one bounded ZIP, manifest and two logs', () async {
    await prepare(9);
    // A PDF file may exist locally but must never enter the shared bundle.
    await File('${lab.path}/${LabL1EvidenceBundle.officialSha256}.pdf')
        .writeAsString('not an actual PDF');
    final result = await LabL1EvidenceBundle.create(
      lab: lab, labHead: head,
    );
    expect(result.zipSha256, matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(result.manifest['batch_count'], 9);
    expect(result.manifest['last_page'], 36);
    expect(result.manifest['cursor_next_page'], 37);
    expect(result.manifest['official_full_page_evidence'], 'HOLD');
    expect(result.manifest['global_not_win'], 'HOLD');
    final zip = ZipDecoder().decodeBytes(await result.file.readAsBytes());
    final names = zip.files.map((f) => f.name).toList();
    expect(names.length, 12);
    expect(names, containsAll(<String>[
      'l1-pages-1-123456.jsonl',
      'l1-pages-33-123456.jsonl',
      'manifest.json',
      'dart-debug.log',
      'native-debug.log',
    ]));
    expect(names.any((n) => n.endsWith('.pdf')), isFalse);
    final manifestEntry = zip.files.singleWhere((f) => f.name == 'manifest.json');
    final manifest = jsonDecode(utf8.decode(manifestEntry.readBytes()!))
        as Map<String, dynamic>;
    expect(manifest['source_pin_basis'],
        'owner_runtime_log_not_independent_pdf_rehash');
    final records = manifest['jsonl'] as List<dynamic>;
    expect(records.length, 9);
    // Regression: verify the manifest hashes the real JSONL bytes, not an
    // unrelated archive SHA implementation with the same class name.
    final firstJsonl = File('${lab.path}/l1-pages-1-123456.jsonl');
    final independentDigest = await cryptography.Sha256()
        .hash(await firstJsonl.readAsBytes());
    final independentHex = independentDigest.bytes
        .map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    expect((records.first as Map)['sha256'], independentHex);
    expect((records.first as Map)['first_page'], 1);
    expect((records.last as Map)['last_page'], 36);
    expect(await File('${lab.path}/l1-next-page.txt').readAsString(), '37\n');
  });

  test('missing middle batch fails closed', () async {
    await prepare(9);
    await File('${lab.path}/l1-pages-5-123456.jsonl').delete();
    await hold();
  });

  test('duplicate first page cannot be silently selected', () async {
    await prepare(1);
    await batch(1, id: '123457');
    await hold();
  });

  test('torn native batch refuses share', () async {
    await prepare(1);
    await File('${lab.path}/l1-pages-5-123456.jsonl.part')
        .writeAsString('partial');
    await hold();
  });

  test('source SHA drift fails before packaging', () async {
    await prepare(1);
    final file = File('${lab.path}/l1-pages-1-123456.jsonl');
    final rows = <String>[];
    for (var i = 1; i <= 4; i++) {
      final bad = row(i);
      bad['pdf_sha256'] = List.filled(64, '0').join();
      rows.add(jsonEncode(bad));
    }
    await file.writeAsString('${rows.join('\n')}\n');
    await hold();
  });

  test('symlinked JSONL cannot enter bundle', () async {
    await prepare(1);
    final file = File('${lab.path}/l1-pages-1-123456.jsonl');
    final external = File('${root.path}/outside.jsonl');
    await file.rename(external.path);
    await Link(file.path).create(external.path);
    await hold();
  });

  test('cursor beyond durable batch fails closed', () async {
    await prepare(1);
    await File('${lab.path}/l1-next-page.txt').writeAsString('9\n');
    await hold();
  });

  test('inflight native marker forbids share', () async {
    await prepare(1);
    await File('${lab.path}/l1-native-inflight.json')
        .writeAsString('unresolved');
    await hold();
  });

  test('bounded log and batch budgets fail closed', () async {
    await prepare(1);
    await File('${lab.path}/issue13_cloud500_diag.log')
        .writeAsBytes(List<int>.filled(
          LabL1EvidenceBundle.maxLogBytes + 1, 65,
        ));
    await hold();
  });

  test('more than twelve batches refuses unbounded archive', () async {
    await prepare(13);
    await hold();
  });

  test('eighteen retained batches export two bounded linked real ZIPs',
      () async {
    await prepare(18);
    final first = await LabL1EvidenceBundle.create(
        lab: lab, labHead: head, windowIndex: 1);
    final second = await LabL1EvidenceBundle.create(
        lab: lab, labHead: head, windowIndex: 2);
    expect(first.manifest['batch_count'], 12);
    expect(second.manifest['batch_count'], 6);
    expect(first.manifest['window_first_page'], 1);
    expect(first.manifest['window_last_page'], 48);
    expect(second.manifest['window_first_page'], 49);
    expect(second.manifest['window_last_page'], 72);
    expect(first.manifest['durable_cursor_next_page'], 73);
    expect(second.manifest['durable_cursor_next_page'], 73);
    expect(second.manifest['previous_window_chain_sha256'],
        first.manifest['window_chain_sha256']);
    expect(first.manifest['window_chain_sha256'],
        matches(RegExp(r'^[0-9a-f]{64}$')));
    expect(first.file.path, isNot(second.file.path));
    for (final result in <LabL1EvidenceBundleResult>[first, second]) {
      final zip = ZipDecoder().decodeBytes(await result.file.readAsBytes());
      final names = zip.files.map((entry) => entry.name).toList();
      expect(names.length, (result.manifest['batch_count'] as int) + 3);
      expect(names.any((name) => name.endsWith('.pdf')), isFalse);
      final embedded = jsonDecode(utf8.decode(zip.files
          .singleWhere((entry) => entry.name == 'manifest.json')
          .readBytes()!)) as Map<String, dynamic>;
      expect(embedded['window_chain_sha256'],
          result.manifest['window_chain_sha256']);
      for (final item in embedded['jsonl'] as List<dynamic>) {
        final entry = item as Map<String, dynamic>;
        final bytes = zip.files.singleWhere(
            (file) => file.name == entry['name']).readBytes()!;
        final digest = await cryptography.Sha256().hash(bytes);
        final hash = digest.bytes.map((b) =>
            b.toRadixString(16).padLeft(2, '0')).join();
        expect(hash, entry['sha256']);
      }
      expect(embedded['official_full_page_evidence'], 'HOLD');
      expect(embedded['global_not_win'], 'HOLD');
      expect(embedded['window_coverage'], 'PARTIAL_WINDOW_NOT_FULL_87000');
    }
    expect(await File('${lab.path}/l1-next-page.txt').readAsString(), '73\n');
    expect((await lab.list().where((f) => f.path.endsWith('.jsonl'))
        .length), 18);
  });

  test('twenty-five batches rotate two ZIP slots with linked third window',
      () async {
    await prepare(25);
    final second = await LabL1EvidenceBundle.create(
        lab: lab, labHead: head, windowIndex: 2);
    final third = await LabL1EvidenceBundle.create(
        lab: lab, labHead: head, windowIndex: 3);
    expect(third.manifest['batch_count'], 1);
    expect(third.manifest['window_first_page'], 97);
    expect(third.manifest['window_last_page'], 100);
    expect(third.manifest['previous_window_chain_sha256'],
        second.manifest['window_chain_sha256']);
    expect(third.manifest['export_slot'], 1);
    expect(third.file.path, endsWith('window-0001.zip'));
    expect(second.file.path, endsWith('window-0002.zip'));
  });

  test('window two refuses a missing earlier batch', () async {
    await prepare(18);
    await File('${lab.path}/l1-pages-5-123456.jsonl').delete();
    await expectLater(
      LabL1EvidenceBundle.create(lab: lab, labHead: head, windowIndex: 2),
      throwsStateError,
    );
    expect(await File('${lab.path}/l1-evidence-share-window-0002.zip')
        .exists(), isFalse);
  });

  test('window refuses duplicate, symlink, torn and pending native data',
      () async {
    await prepare(18);
    await batch(1, id: '123457');
    await expectLater(
      LabL1EvidenceBundle.create(lab: lab, labHead: head, windowIndex: 2),
      throwsStateError);
    await File('${lab.path}/l1-pages-1-123457.jsonl').delete();
    final first = File('${lab.path}/l1-pages-1-123456.jsonl');
    final outside = File('${root.path}/outside.jsonl');
    await first.rename(outside.path);
    await Link(first.path).create(outside.path);
    await expectLater(
      LabL1EvidenceBundle.create(lab: lab, labHead: head, windowIndex: 2),
      throwsStateError);
    await Link(first.path).delete();
    await outside.rename(first.path);
    await File('${lab.path}/l1-pages-73-123456.jsonl.part')
        .writeAsString('torn');
    await expectLater(
      LabL1EvidenceBundle.create(lab: lab, labHead: head, windowIndex: 2),
      throwsStateError);
    await File('${lab.path}/l1-pages-73-123456.jsonl.part').delete();
    await File('${lab.path}/l1-native-inflight.json')
        .writeAsString('pending');
    await expectLater(
      LabL1EvidenceBundle.create(lab: lab, labHead: head, windowIndex: 2),
      throwsStateError);
  });

  test('window source mutation cleans partial ZIP, keeps cursor and JSONL',
      () async {
    await prepare(18);
    final first = File('${lab.path}/l1-pages-1-123456.jsonl');
    await expectLater(
      LabL1EvidenceBundle.create(
        lab: lab, labHead: head, windowIndex: 2,
        afterArchiveWriteForTesting: () async {
          await first.writeAsString('changed');
        },
      ), throwsStateError);
    expect(await File('${lab.path}/l1-evidence-share-window-0002.zip.part')
        .exists(), isFalse);
    expect(await File('${lab.path}/l1-evidence-share-window-0002.zip')
        .exists(), isFalse);
    expect(await File('${lab.path}/l1-next-page.txt').readAsString(), '73\n');
  });

  test('window cursor drift after ZIP creation is rejected and cleaned',
      () async {
    await prepare(18);
    await expectLater(
      LabL1EvidenceBundle.create(
        lab: lab, labHead: head, windowIndex: 2,
        afterArchiveWriteForTesting: () async {
          await File('${lab.path}/l1-next-page.txt').writeAsString('77\n');
        },
      ), throwsStateError);
    expect(await File('${lab.path}/l1-evidence-share-window-0002.zip.part')
        .exists(), isFalse);
    expect(await File('${lab.path}/l1-evidence-share-window-0002.zip')
        .exists(), isFalse);
  });


  // Bound fake-clock pumping; runAsync can deadlock with file-backed startup.
  // Never treat an incomplete initialization as a ready, enabled Lab.
  Future<void> waitForLabStatus(WidgetTester tester, String status) async {
    for (var attempt = 0; attempt < 100; attempt++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text(status).evaluate().isNotEmpty) return;
      if (status != 'LAB_INIT_HOLD' &&
          find.text('LAB_INIT_HOLD').evaluate().isNotEmpty) {
        fail('Lab initialization entered HOLD instead of $status');
      }
      // Fixture-backed startup now exercises the real durable fence.
      // Yield to filesystem I/O without awaiting widget-zone futures.
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      });
    }
    expect(find.text(status), findsOneWidget);
  }

  test('real diagnostic log directory refuses append', () async {
    final log = File('${lab.path}/issue13_cloud500_diag.log');
    await log.delete();
    await Directory(log.path).create();
    await expectLater(
      log.writeAsString('ACTION_FAIL\n', mode: FileMode.append, flush: true),
      throwsA(isA<FileSystemException>()),
    );
  });

  testWidgets('V5.8e actual Lab page remains disabled before pair verification',
      (tester) async {
    final startup = Completer<void>();
    final hooks = Cloud500DiagnosticTestHooks(initialize: () => startup.future);
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks: hooks));
    final button = find.byKey(
      const ValueKey<String>('lab-may-june-dual-positive-action'),
    );
    await tester.scrollUntilVisible(button, 220.0,
        scrollable: find.byType(Scrollable).first);
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    startup.complete();
    await tester.pump();
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(button);
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(find.textContaining('雙 PDF 隔離診斷候選一致'), findsNothing);
  });

  testWidgets('V5.8e real button routes only when every presentation gate permits',
      (tester) async {
    var dispatches = 0;
    final button = find.byKey(
      const ValueKey<String>('lab-may-june-dual-positive-action'),
    );
    Future<void> show({
      bool disabled = false, bool pair = true, bool opened = true,
      bool unresolved = false,
    }) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: LabMayJuneDualPositiveAction(
          actionsDisabled: disabled, pairVerified: pair,
          openVerified: opened, probeUnresolved: unresolved,
          onPressed: () { dispatches++; },
        ),
      )));
      await tester.pump();
    }
    await show(disabled: true);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(button);
    await show(pair: false);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(button);
    await show(opened: false);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(button);
    await show(unresolved: true);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.tap(button);
    expect(dispatches, 0);
    await show();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
    await tester.tap(button);
    await tester.pump();
    expect(dispatches, 1);
    await show(unresolved: true);
    await tester.tap(button);
    await tester.pump();
    expect(dispatches, 1);
  });

  // A real page tap drives the real Dart fence and MethodChannel codec;
  // only platform file selection and the Android worker are synthetic.
  for (final positive in <bool>[true, false]) {
    testWidgets('V5.8e page to channel retains custody (positive=$positive)',
        (tester) async {
      const channel = MethodChannel('pdf_text');
      final messenger = TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger;
      final draw = File('${lab.path}/draw-fixture.pdf')..writeAsStringSync('draw');
      final sorted = File('${lab.path}/sorted-fixture.pdf')..writeAsStringSync('sorted');
      final marker = File('${lab.path}/l1-native-inflight.json');
      final commands = <String>[];
      File? dualReceipt;
      final actionLogs = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        final args = Map<String, dynamic>.from(call.arguments as Map);
        if (call.method == 'verifyLabOwnerPdfPair') {
          expect(args, {'sortedPath': sorted.path, 'drawPath': draw.path});
          return {
            'authority': 'LAB_OWNER_ATTESTED_BYTES_ONLY',
            'drawSha256': LabL1DispatchFence.mayJuneDrawSha256,
            'sortedSha256': LabL1DispatchFence.mayJuneSortedSha256,
          };
        }
        expect(call.method, 'startPlatformPdfProbe');
        final command = args['candidate'] as String;
        final request = args['requestId'] as String;
        commands.add(command);
        expect(marker.existsSync(), isTrue);
        final reservation = jsonDecode(marker.readAsStringSync()) as Map;
        expect(reservation['request_id'], request);
        final result = File(args['resultPath'] as String);
        expect(result.existsSync(), isFalse);
        if (command.startsWith('LAB_MAY_JUNE_OPEN:')) {
          final role = command.split(':').last;
          expect(args['path'], role == 'sorted' ? sorted.path : draw.path);
          expect(args.containsKey('sorted_pdf_path'), isFalse);
          result.writeAsStringSync(jsonEncode({
            'request_id': request, 'status': 'complete',
            'stage': 'L1_OWNER_RENDERER_OPEN_COMPLETE',
            'role': role, 'page_count': 77000,
            'authority': 'LAB_OWNER_ATTESTED_BYTES_ONLY',
            'global_not_win': 'HOLD',
          }), flush: true);
          return true;
        }
        expect(command, 'LAB_MAY_JUNE_DUAL_POSITIVE:AA00000000:7');
        expect(args['path'], draw.absolute.path);
        expect(args['sorted_pdf_path'], sorted.absolute.path);
        expect(reservation['candidate'], 'AA00000000');
        final tokens = List<String>.generate(
          50, (i) => 'AA${i.toString().padLeft(8, '0')}',
        );
        dualReceipt = result;
        result.writeAsStringSync(jsonEncode({
          'request_id': request, 'candidate': 'AA00000000', 'draw_page': 7,
          'draw_sha256': LabL1DispatchFence.mayJuneDrawSha256,
          'sorted_sha256': LabL1DispatchFence.mayJuneSortedSha256,
          'status': positive ? 'complete' : 'failure',
          'stage': positive ? 'L1_OWNER_DUAL_POSITIVE_COMPLETE' : 'L1_OWNER_DUAL_HOLD',
          'authority': 'LAB_DIAGNOSTIC_ONLY', 'global_not_win': 'HOLD',
          'page_count': 77000, 'draw_pages_read': 1, 'sorted_page': 8,
          'sorted_pages_read': 17, 'draw_extraction_complete': true,
          'sorted_extraction_complete': true,
          'draw_tokens': tokens.reversed.toList(), 'sorted_tokens': tokens,
        }), flush: true);
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(Cloud500DiagnosticApp(testHooks:
        Cloud500DiagnosticTestHooks(
          initialize: () async {}, labDirectory: lab,
          pickMayJunePath: (isSorted) async => isSorted ? sorted.path : draw.path,
          writeLog: (line) async {
            actionLogs.add(line);
          },
        ),
      ));
      await waitForLabStatus(tester, '就緒');
      Future<void> reveal(Finder finder) async {
        // The long ListView can retain a built but clipped control after
        // TextField focus scrolls it. Center the actual render target.
        await tester.scrollUntilVisible(finder, 180.0,
            scrollable: find.byType(Scrollable).first);
        await tester.pump();
        await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
        await tester.pump();
      }
      Future<void> action(Finder finder, {bool succeeds = true}) async {
        await reveal(finder);
        expect(finder.hitTestable(), findsOneWidget,
            reason: 'Action target must receive pointer events before tap');
        final offset = actionLogs.length;
        // CI143: awaiting a fake-zone Completer in runAsync stalled even
        // the first picker tap. Drive the widget clock outside runAsync,
        // and yield briefly to real file I/O without waiting on UI futures.
        await tester.tap(finder);
        final wall = Stopwatch()..start();
        String? terminal;
        while (wall.elapsed < const Duration(seconds: 8)) {
          await tester.pump(const Duration(milliseconds: 50));
          await tester.runAsync(() async {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          });
          await tester.pump();
          final newLogs = actionLogs.skip(offset);
          for (final line in newLogs) {
            if (line.contains('ACTION_OK name=') ||
                line.contains('ACTION_FAIL name=')) {
              terminal = line;
              break;
            }
          }
          if (terminal != null) break;
        }
        expect(terminal, isNotNull,
            reason: 'Action did not finish: ${actionLogs.skip(offset).join(" | ")}');
        expect(terminal, contains(succeeds ? 'ACTION_OK name=' : 'ACTION_FAIL name='));
        // Drain _run's status update/finally before the next interaction.
        await tester.pump();
        await tester.pump();
      }
      await action(find.text('選擇排序版 PDF'));
      await action(find.text('選擇開獎順序版 PDF'));
      await action(find.text('驗證 5–6 月雙 PDF'));
      await action(find.text('隔離解析雙 PDF 頁數'));
      expect(commands, ['LAB_MAY_JUNE_OPEN:sorted', 'LAB_MAY_JUNE_OPEN:draw_order']);
      final page = find.widgetWithText(TextField, '開獎順序版指定頁（1–77000）');
      await reveal(page);
      await tester.enterText(page, '7');
      final candidate = find.widgetWithText(TextField, '排序版完整10碼（AB12345678）');
      await reveal(candidate);
      await tester.enterText(candidate, 'AA00000000');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      final button = find.byKey(const ValueKey<String>('lab-may-june-dual-positive-action'));
      await reveal(button);
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      await action(button, succeeds: positive);
      expect(commands.length, 3);
      expect(dualReceipt?.existsSync(), isTrue);
      expect(marker.existsSync(), !positive);
      await reveal(button);
      expect(tester.widget<FilledButton>(button).onPressed,
          positive ? isNotNull : isNull);
      if (positive) {
        final result = find.textContaining('雙 PDF 隔離診斷候選一致 AA00000000');
        await reveal(result);
        expect(result, findsOneWidget);
        expect(find.textContaining('尚非正式中獎判定／global NOT_WIN HOLD'), findsWidgets);
      } else {
        expect(find.textContaining('雙 PDF 隔離診斷候選一致'), findsNothing);
        await tester.tap(button);
        await tester.pump();
        expect(commands.length, 3);
      }
    });
  }

  // G07: actual new page state over a retained on-disk reservation.
  // This models UI restart, not Android process kill or APK upgrade.
  for (final scenario in <String>['missing', 'complete', 'legacy']) {
    testWidgets('G07 startup reconciles retained fence ($scenario)',
        (tester) async {
      const channel = MethodChannel('pdf_text');
      const request = '1234567890123456';
      const candidate = 'AA00000000';
      final marker = File('${lab.path}/l1-native-inflight.json');
      final receipt = File('${lab.path}/platform_probe_$request.json');
      final cursor = File('${lab.path}/l1-next-page.txt');
      cursor.writeAsStringSync('73\n', flush: true);
      await tester.runAsync(() async {
        final fence = LabL1DispatchFence(lab);
        if (scenario == 'legacy') {
          await fence.begin(
            firstPage: 73, requestId: request,
            pdfSha256: LabL1EvidenceBundle.officialSha256,
          );
        } else {
          await fence.beginDualPositive(
            candidate: candidate, drawPage: 7, requestId: request,
          );
        }
        if (scenario == 'complete') {
          final tokens = List<String>.generate(
            50, (i) => 'AA${i.toString().padLeft(8, '0')}',
          );
          await receipt.writeAsString(jsonEncode({
            'request_id': request, 'candidate': candidate, 'draw_page': 7,
            'draw_sha256': LabL1DispatchFence.mayJuneDrawSha256,
            'sorted_sha256': LabL1DispatchFence.mayJuneSortedSha256,
            'status': 'complete', 'stage': 'L1_OWNER_DUAL_POSITIVE_COMPLETE',
            'authority': 'LAB_DIAGNOSTIC_ONLY', 'global_not_win': 'HOLD',
            'page_count': 77000, 'draw_pages_read': 1, 'sorted_page': 8,
            'sorted_pages_read': 17, 'draw_extraction_complete': true,
            'sorted_extraction_complete': true,
            'draw_tokens': tokens.reversed.toList(), 'sorted_tokens': tokens,
          }), flush: true);
        }
      });
      final originalMarker = marker.readAsBytesSync();
      final originalReceipt = receipt.existsSync() ? receipt.readAsBytesSync() : null;
      final messenger = TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger;
      var calls = 0;
      messenger.setMockMethodCallHandler(channel, (_) async {
        calls++;
        throw StateError('Unexpected startup channel dispatch');
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(Cloud500DiagnosticApp(testHooks:
        Cloud500DiagnosticTestHooks(initialize: () async {}, labDirectory: lab),
      ));
      final held = scenario != 'complete';
      await waitForLabStatus(tester, held ? 'L1_NATIVE_RECOVERY_HOLD' : '就緒');
      expect(find.text(held ? '就緒' : 'L1_NATIVE_RECOVERY_HOLD'), findsNothing);
      expect(marker.existsSync(), held);
      if (held) {
        expect(marker.readAsBytesSync(), originalMarker);
      } else {
        expect(receipt.readAsBytesSync(), originalReceipt);
      }
      expect(cursor.readAsStringSync(), '73\n');
      final banner = find.byKey(const ValueKey<String>('lab-startup-fence-hold'));
      if (held) {
        await tester.scrollUntilVisible(banner, 180.0,
            scrollable: find.byType(Scrollable).first);
        await tester.pump();
        expect(banner, findsOneWidget);
      }
      final open = find.widgetWithText(FilledButton, '隔離解析雙 PDF 頁數');
      await tester.scrollUntilVisible(open, 180.0,
          scrollable: find.byType(Scrollable).first);
      await tester.pump();
      expect(tester.widget<FilledButton>(open).onPressed, isNull);
      final dual = find.byKey(const ValueKey<String>('lab-may-june-dual-positive-action'));
      await tester.scrollUntilVisible(dual, 180.0,
          scrollable: find.byType(Scrollable).first);
      await Scrollable.ensureVisible(tester.element(dual), alignment: 0.5);
      await tester.pump();
      expect(tester.widget<FilledButton>(dual).onPressed, isNull);
      expect(dual.hitTestable(), findsOneWidget);
      await tester.tap(dual);
      await tester.pump();
      expect(calls, 0);
      expect(find.textContaining('雙 PDF 隔離診斷候選一致'), findsNothing);
      if (held) expect(marker.readAsBytesSync(), originalMarker);
    });
  }

  testWidgets('unwritable Lab log cannot suppress share failure feedback', (tester) async {
    var logWritable = true;
    final hooks = Cloud500DiagnosticTestHooks(
      initialize: () async {},
      writeLog: (_) async { if (!logWritable) throw FileSystemException('LAB_LOG_UNWRITABLE'); },
      shareEvidenceBundle: () async { throw StateError('L1_BUNDLE_HOLD'); },
    );
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks: hooks));
    await waitForLabStatus(tester, '就緒');
    expect(find.text('LAB_INIT_HOLD'), findsNothing);
    logWritable = false;
    final button = find.text('分包分享 JSONL＋SHA Manifest＋Debug Log');
    await tester.scrollUntilVisible(button, 220.0, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('分包匯出失敗'), findsWidgets);
    expect(find.textContaining('LAB_LOG_WRITE_FAILED'), findsWidgets);
  });


  testWidgets('initialization failure holds all Lab actions without dispatch', (tester) async {
    final hooks = Cloud500DiagnosticTestHooks(
      initialize: () async { throw StateError('STORAGE_UNAVAILABLE'); },
    );
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks: hooks));
    await waitForLabStatus(tester, 'LAB_INIT_HOLD');
    expect(find.text('就緒'), findsNothing);
    final button = find.text('分包分享 JSONL＋SHA Manifest＋Debug Log');
    await tester.scrollUntilVisible(button, 220.0, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    final action = tester.widget<OutlinedButton>(find.ancestor(
      of: button, matching: find.byType(OutlinedButton),
    ));
    expect(action.onPressed, isNull);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('stalled initialization times out and cannot enable late actions', (tester) async {
    final pending = Completer<void>();
    // Short, injected deadline exercises the same Future.timeout branch as
    // the 30-second production path without a single 31-second fake-clock jump.
    final hooks = Cloud500DiagnosticTestHooks(
      initialize: () => pending.future,
      initializationTimeout: const Duration(milliseconds: 100),
    );
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks: hooks));
    await tester.pump(); // Ensure startup Future.timeout is registered.
    expect(find.text('初始化中…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('LAB_INIT_HOLD'), findsNothing);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(); // Drain timeout error microtasks and rebuild.
    expect(find.text('LAB_INIT_HOLD'), findsOneWidget);
    final button = find.text('分包分享 JSONL＋SHA Manifest＋Debug Log');
    await tester.scrollUntilVisible(button, 220.0, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    var action = tester.widget<OutlinedButton>(find.ancestor(
      of: button, matching: find.byType(OutlinedButton),
    ));
    expect(action.onPressed, isNull);
    pending.complete();
    await tester.pump();
    // The status is above the scrolled action in a lazily built ListView.
    // Return it to the viewport before asserting the late-completion HOLD;
    // do not weaken the separate disabled-action assertion.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await tester.pump();
    expect(find.text('LAB_INIT_HOLD'), findsOneWidget);
    await tester.scrollUntilVisible(
      button, 220.0, scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    action = tester.widget<OutlinedButton>(find.ancestor(
      of: button, matching: find.byType(OutlinedButton),
    ));
    expect(action.onPressed, isNull);
  });

  testWidgets('scrolled share action shows immediate visible failure', (tester) async {
    final hooks = Cloud500DiagnosticTestHooks(
      initialize: () async {},
      writeLog: (_) async {},
      shareEvidenceBundle: () async { throw StateError('L1_BUNDLE_MISSING_BATCH'); },
    );
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks: hooks));
    await waitForLabStatus(tester, '就緒');
    final button = find.text('分包分享 JSONL＋SHA Manifest＋Debug Log');
    await tester.scrollUntilVisible(button, 220.0, scrollable: find.byType(Scrollable).first);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.textContaining('分包匯出失敗'), findsWidgets);
  });
}
