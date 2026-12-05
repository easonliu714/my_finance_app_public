import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const sha =
      'f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571';
  const request = '1234567890123456';
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('l1-dispatch-fence-');
  });
  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  Matcher unresolved() => isA<StateError>().having(
        (e) => e.toString(),
        'unresolved native process',
        contains(LabL1DispatchFence.unresolved),
      );

  test('V5.8e UI exposes only guarded diagnostic adapter, not legacy route',
      () async {
    final source = await File('lib/issue13_cloud500_diag_main.dart')
        .readAsString();
    final start = source.indexOf('Future<void> _verifyMayJuneDualPositive()');
    expect(start, greaterThanOrEqualTo(0));
    final end = source.indexOf('Widget build(BuildContext context)', start);
    expect(end, greaterThan(start));
    final action = source.substring(start, end);
    expect(action, contains('_mayJunePairVerified'));
    expect(action, contains('_mayJuneOpenVerified'));
    expect(action, contains('_mayJuneProbeUnresolved'));
    expect(action, contains('await fence.requireClear()'));
    expect(action, contains('await fence.dispatchDualPositive('));
    expect(action, isNot(contains('_runPlatformProbe(')));
    expect(action, contains('drawSource: File(draw)'));
    expect(action, contains('sortedSource: File(sorted)'));
    expect(action.indexOf('_mayJuneProbeUnresolved = true'),
        lessThan(action.indexOf('await fence.dispatchDualPositive(')));
    expect(action.indexOf('_mayJuneProbeUnresolved = false'),
        greaterThan(action.indexOf('await fence.dispatchDualPositive(')));
    // Regression for CI140: regex replacement must not duplicate source suffix.
    expect(action, contains(r"RegExp(r'^[A-Z]{2}[0-9]{8}$').hasMatch(candidate)"));
    expect(RegExp(r'Widget build\(BuildContext context\)').allMatches(source).length, 2);
    expect(RegExp(r'Future<void> _verifyMayJuneDualPositive\(\)').allMatches(source).length, 1);
    expect(action, contains('global NOT_WIN HOLD'));
    expect(source, contains('_verifyMayJuneDualPositive),'));
  });

  group('V5 dual positive durable receipt', () {
    const candidate = 'AA00000000';
    File terminal() => File('${directory.path}/platform_probe_$request.json');
    Map<String, dynamic> receipt() {
      final tokens = List<String>.generate(
        50, (i) => 'AA${i.toString().padLeft(8, '0')}',
      );
      return {
        'request_id': request,
        'candidate': candidate,
        'draw_page': 7,
        'draw_sha256': LabL1DispatchFence.mayJuneDrawSha256,
        'sorted_sha256': LabL1DispatchFence.mayJuneSortedSha256,
        'status': 'complete',
        'stage': 'L1_OWNER_DUAL_POSITIVE_COMPLETE',
        'authority': 'LAB_DIAGNOSTIC_ONLY',
        'global_not_win': 'HOLD',
        'page_count': 77000,
        'draw_pages_read': 1,
        'sorted_page': 8,
        'sorted_pages_read': 17,
        'draw_extraction_complete': true,
        'sorted_extraction_complete': true,
        'draw_tokens': tokens.reversed.toList(),
        'sorted_tokens': tokens,
      };
    }

    Future<void> begin(LabL1DispatchFence fence) => fence.beginDualPositive(
      candidate: candidate, drawPage: 7, requestId: request,
    );

    test('restart admits complete receipt and retains evidence', () async {
      await begin(LabL1DispatchFence(directory));
      final restarted = LabL1DispatchFence(directory);
      await expectLater(restarted.recoverOwnerOpen(), throwsA(unresolved()));
      await terminal().writeAsString(jsonEncode(receipt()), flush: true);
      expect(await restarted.recoverOwnerOpen(), isTrue);
      await restarted.requireClear();
      expect(await terminal().exists(), isTrue);
      expect(await restarted.recoverOwnerOpen(), isFalse);
      await expectLater(begin(restarted), throwsA(unresolved()));
    });

    test('invalid evidence never releases marker', () async {
      final fence = LabL1DispatchFence(directory);
      await begin(fence);
      final marker = File('${directory.path}/l1-native-inflight.json');
      final original = await marker.readAsBytes();
      final invalid = <String, dynamic>{
        'request_id': '999',
        'candidate': 'AA00000001',
        'draw_page': 8,
        'draw_sha256': sha,
        'sorted_sha256': sha,
        'authority': 'PRODUCTION',
        'global_not_win': 'NOT_WIN',
        'sorted_pages_read': 18,
        'draw_pages_read': 2,
        'sorted_extraction_complete': false,
        'draw_extraction_complete': false,
        'draw_tokens': List<String>.filled(50, candidate),
        'sorted_tokens': (receipt()['sorted_tokens'] as List).reversed.toList(),
      };
      for (final entry in invalid.entries) {
        await terminal().writeAsString(
          jsonEncode({...receipt(), entry.key: entry.value}), flush: true,
        );
        await expectLater(fence.recoverOwnerOpen(), throwsA(unresolved()));
        expect(await marker.readAsBytes(), original, reason: entry.key);
      }
      await terminal().writeAsString(List.filled(4097, 'x').join());
      await expectLater(fence.recoverOwnerOpen(), throwsA(unresolved()));
      expect(await marker.readAsBytes(), original);
    });

    test('V5 orchestration reserves before dispatch and releases only retained positive', () async {
      final fence = LabL1DispatchFence(directory);
      var calls = 0;
      await fence.runDualPositive(
        candidate: candidate, drawPage: 7, requestId: request,
        dispatch: () async {
          calls++;
          await fence.requireDualReservation(
            candidate: candidate, drawPage: 7, requestId: request,
          );
          await expectLater(fence.requireClear(), throwsA(unresolved()));
          await terminal().writeAsString(jsonEncode(receipt()), flush: true);
          final result = await fence.readDualReceipt(
            candidate: candidate, drawPage: 7, requestId: request,
          );
          expect(result['candidate'], candidate);
        },
      );
      expect(calls, 1);
      await fence.requireClear();
      expect(await terminal().exists(), isTrue);
      await expectLater(fence.runDualPositive(
        candidate: candidate, drawPage: 7, requestId: request,
        dispatch: () async { calls++; },
      ), throwsA(unresolved()));
      expect(calls, 1);
    });

    test('V5 failed dispatch retains reservation and prevents second dispatch', () async {
      final fence = LabL1DispatchFence(directory);
      var calls = 0;
      await expectLater(fence.runDualPositive(
        candidate: candidate, drawPage: 7, requestId: request,
        dispatch: () async {
          calls++;
          throw StateError('native dispatch failure');
        },
      ), throwsStateError);
      final restarted = LabL1DispatchFence(directory);
      await expectLater(restarted.runDualPositive(
        candidate: candidate, drawPage: 7, requestId: '999',
        dispatch: () async { calls++; },
      ), throwsA(unresolved()));
      expect(calls, 1);
      await expectLater(restarted.recoverOwnerOpen(), throwsA(unresolved()));
    });

    test('V5 return without retained receipt never releases marker', () async {
      final fence = LabL1DispatchFence(directory);
      await expectLater(fence.runDualPositive(
        candidate: candidate, drawPage: 7, requestId: request,
        dispatch: () async {},
      ), throwsA(unresolved()));
      await expectLater(fence.requireClear(), throwsA(unresolved()));
    });

    test('V5 linked or malformed receipt cannot be admitted', () async {
      final fence = LabL1DispatchFence(directory);
      final outside = File('${directory.path}/other.json');
      final original = jsonEncode(receipt());
      await outside.writeAsString(original);
      await expectLater(fence.runDualPositive(
        candidate: candidate, drawPage: 7, requestId: request,
        dispatch: () async {
          await Link(terminal().path).create(outside.path);
        },
      ), throwsA(unresolved()));
      expect(await outside.readAsString(), original);
      await Link(terminal().path).delete();
      await terminal().writeAsString('{');
      await expectLater(fence.recoverOwnerOpen(), throwsA(unresolved()));
      await expectLater(fence.requireClear(), throwsA(unresolved()));
    });

    group('dedicated V5 MethodChannel adapter', () {
      const channel = MethodChannel('test_v5_pdf');
      final messenger = TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger;
      late File draw;
      late File sorted;
      late LabL1DispatchFence fence;
      setUp(() async {
        draw = File('${directory.path}/draw.pdf');
        sorted = File('${directory.path}/sorted.pdf');
        await draw.writeAsString('draw fixture');
        await sorted.writeAsString('sorted fixture');
        fence = LabL1DispatchFence(directory);
      });
      tearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
      });

      Future<void> dispatch({File? sortedOverride,
          Duration timeout = const Duration(seconds: 2)}) =>
          fence.dispatchDualPositive(
            candidate: candidate, drawPage: 7, requestId: request,
            drawSource: draw, sortedSource: sortedOverride ?? sorted,
            channel: channel, timeout: timeout,
            pollInterval: const Duration(milliseconds: 1),
          );

      test('pins both role paths and command, retains valid receipt', () async {
        var calls = 0;
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls++;
          expect(call.method, 'startPlatformPdfProbe');
          expect(call.arguments, {
            'path': draw.absolute.path,
            'sorted_pdf_path': sorted.absolute.path,
            'resultPath': terminal().path,
            'requestId': request,
            'candidate': 'LAB_MAY_JUNE_DUAL_POSITIVE:$candidate:7',
          });
          await fence.requireDualReservation(
            candidate: candidate, drawPage: 7, requestId: request,
          );
          await terminal().writeAsString(jsonEncode(receipt()), flush: true);
          return true;
        });
        await dispatch();
        expect(calls, 1);
        await fence.requireClear();
        expect(await terminal().exists(), isTrue);
        await expectLater(dispatch(), throwsA(unresolved()));
        expect(calls, 1);
      });

      test('negative acknowledgement retains reservation', () async {
        messenger.setMockMethodCallHandler(channel, (call) async => false);
        await expectLater(dispatch(), throwsA(unresolved()));
        await expectLater(fence.requireClear(), throwsA(unresolved()));
      });

      test('wrong request receipt remains HOLD without deletion', () async {
        messenger.setMockMethodCallHandler(channel, (call) async {
          await terminal().writeAsString(jsonEncode({
            ...receipt(), 'request_id': '999',
          }), flush: true);
          return true;
        });
        await expectLater(dispatch(), throwsA(unresolved()));
        await expectLater(fence.requireClear(), throwsA(unresolved()));
        expect(await terminal().exists(), isTrue);
      });

      test('missing receipt times out without releasing marker', () async {
        messenger.setMockMethodCallHandler(channel, (call) async => true);
        await expectLater(dispatch(
          timeout: const Duration(milliseconds: 100),
        ), throwsA(unresolved()));
        await expectLater(fence.requireClear(), throwsA(unresolved()));
      });

      test('native diagnostic miss is failure, not a released positive', () async {
        messenger.setMockMethodCallHandler(channel, (call) async {
          await terminal().writeAsString(jsonEncode({
            'request_id': request,
            'status': 'failure',
            'stage': 'L1_OWNER_DUAL_HOLD',
            'global_not_win': 'HOLD',
          }), flush: true);
          return true;
        });
        await expectLater(dispatch(), throwsA(unresolved()));
        await expectLater(fence.requireClear(), throwsA(unresolved()));
        expect(await terminal().exists(), isTrue);
      });

      test('same source fails before reservation or dispatch', () async {
        var calls = 0;
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls++;
          return true;
        });
        await expectLater(dispatch(sortedOverride: draw),
            throwsA(unresolved()));
        expect(calls, 0);
        await fence.requireClear();
      });
    });

    test('preexisting receipt blocks reservation without overwrite', () async {
      final file = terminal();
      await file.writeAsString('retained');
      final fence = LabL1DispatchFence(directory);
      await expectLater(begin(fence), throwsA(unresolved()));
      await fence.requireClear();
      expect(await file.readAsString(), 'retained');
    });
  });

  test('exclusive marker blocks duplicate and survives app restart', () async {
    final first = LabL1DispatchFence(directory);
    await first.begin(firstPage: 1, requestId: request, pdfSha256: sha);
    final restarted = LabL1DispatchFence(directory);
    await expectLater(restarted.requireClear(), throwsA(unresolved()));
    await expectLater(
      restarted.begin(firstPage: 1, requestId: request, pdfSha256: sha),
      throwsA(unresolved()),
    );
    expect(
      await File('${directory.path}/l1-native-inflight.json').exists(),
      isTrue,
    );
  });

  test('concurrent dispatch reservations permit only one durable marker',
      () async {
    Future<bool> attempt(LabL1DispatchFence fence, int page, String id) async {
      try {
        await fence.begin(firstPage: page, requestId: id, pdfSha256: sha);
        return true;
      } on StateError {
        return false;
      }
    }

    final first = LabL1DispatchFence(directory);
    final second = LabL1DispatchFence(directory);
    final results = await Future.wait(<Future<bool>>[
      attempt(first, 1, request),
      attempt(second, 5, '1234567890123457'),
    ]);
    expect(results.where((result) => result).length, 1);
    final marker = File('${directory.path}/l1-native-inflight.json');
    final bytes = await marker.readAsString();
    expect(bytes.trimRight().split('\\n').length, 1);
    expect(bytes, contains('"pdf_sha256":"$sha"'));
    expect(
      bytes,
      contains(results.first
          ? '"request_id":"$request"'
          : '"request_id":"1234567890123457"'),
    );
    await expectLater(first.requireClear(), throwsA(unresolved()));
    await expectLater(second.requireClear(), throwsA(unresolved()));
  });

  test('existing valid marker bytes are never overwritten by a second begin',
      () async {
    final fence = LabL1DispatchFence(directory);
    await fence.begin(firstPage: 1, requestId: request, pdfSha256: sha);
    final marker = File('${directory.path}/l1-native-inflight.json');
    final before = await marker.readAsBytes();
    await expectLater(
      LabL1DispatchFence(directory).begin(
        firstPage: 5,
        requestId: '1234567890123457',
        pdfSha256: sha,
      ),
      throwsA(unresolved()),
    );
    expect(await marker.readAsBytes(), before);
  });

  test('wrong request, page or source cannot clear in-flight evidence', () async {
    final fence = LabL1DispatchFence(directory);
    await fence.begin(firstPage: 5, requestId: request, pdfSha256: sha);
    final wrong = <(int, String, String)>[
      (5, '9999999999999999', sha),
      (1, request, sha),
      (5, request, List<String>.filled(64, '0').join()),
    ];
    for (final args in wrong) {
      await expectLater(
        fence.complete(
          firstPage: args.$1,
          requestId: args.$2,
          pdfSha256: args.$3,
        ),
        throwsA(unresolved()),
      );
    }
    await expectLater(fence.requireClear(), throwsA(unresolved()));
    await fence.complete(firstPage: 5, requestId: request, pdfSha256: sha);
    await fence.requireClear();
  });

  test('torn or malformed marker remains HOLD', () async {
    final marker = File('${directory.path}/l1-native-inflight.json');
    await marker.writeAsString('{"version":1');
    final fence = LabL1DispatchFence(directory);
    await expectLater(fence.requireClear(), throwsA(unresolved()));
    await expectLater(
      fence.complete(firstPage: 1, requestId: request, pdfSha256: sha),
      throwsA(unresolved()),
    );
    expect(await marker.readAsString(), '{"version":1');
  });

  test('symlinked marker is not followed or overwritten', () async {
    final target = File('${directory.path}/outside.txt');
    await target.writeAsString('preserve');
    final link = Link('${directory.path}/l1-native-inflight.json');
    await link.create(target.path);
    final fence = LabL1DispatchFence(directory);
    await expectLater(fence.requireClear(), throwsA(unresolved()));
    await expectLater(
      fence.begin(firstPage: 1, requestId: request, pdfSha256: sha),
      throwsA(unresolved()),
    );
    expect(await target.readAsString(), 'preserve');
  });

  Map<String, dynamic> ownerTerminal(String role, String id) => <String, dynamic>{
        'request_id': id,
        'status': 'complete',
        'stage': 'L1_OWNER_RENDERER_OPEN_COMPLETE',
        'role': role,
        'page_count': 77000,
        'authority': 'LAB_OWNER_ATTESTED_BYTES_ONLY',
        'global_not_win': 'HOLD',
      };

  test('owner-open marker survives restart and blocks other period export',
      () async {
    await LabL1DispatchFence(directory).beginOwnerOpen(
      role: 'sorted', requestId: request,
    );
    final restarted = LabL1DispatchFence(directory);
    await expectLater(restarted.requireClear(), throwsA(unresolved()));
    await expectLater(
      restarted.begin(firstPage: 1, requestId: request, pdfSha256: sha),
      throwsA(unresolved()),
    );
    await expectLater(
      restarted.beginOwnerOpen(role: 'draw_order', requestId: request),
      throwsA(unresolved()),
    );
  });

  test('only matching role and closed terminal can clear owner-open marker',
      () async {
    final fence = LabL1DispatchFence(directory);
    await fence.beginOwnerOpen(role: 'sorted', requestId: request);
    final restarted = LabL1DispatchFence(directory);
    for (final invalid in <Map<String, dynamic>>[
      {...ownerTerminal('sorted', request), 'status': 'process_exit'},
      {...ownerTerminal('sorted', request), 'status': 'failure'},
      {...ownerTerminal('sorted', request), 'page_count': 76999},
      {...ownerTerminal('sorted', request), 'stage': 'PLATFORM_RENDERER_OPEN_OK'},
      {...ownerTerminal('sorted', request), 'global_not_win': 'PASS'},
      {...ownerTerminal('sorted', request), 'authority': 'unknown'},
      ownerTerminal('draw_order', request),
      ownerTerminal('sorted', '999'),
    ]) {
      await expectLater(
        restarted.completeOwnerOpen(role: 'sorted', requestId: request,
          result: invalid),
        throwsA(unresolved()),
      );
      await expectLater(restarted.requireClear(), throwsA(unresolved()));
    }
    await expectLater(
      restarted.completeOwnerOpen(role: 'draw_order', requestId: request,
        result: ownerTerminal('draw_order', request)),
      throwsA(unresolved()),
    );
    await expectLater(
      restarted.complete(firstPage: 1, requestId: request, pdfSha256: sha),
      throwsA(unresolved()),
    );
    await restarted.completeOwnerOpen(role: 'sorted', requestId: request,
      result: ownerTerminal('sorted', request));
    await restarted.requireClear();
    await restarted.beginOwnerOpen(role: 'draw_order', requestId: '999');
    await expectLater(restarted.requireClear(), throwsA(unresolved()));
  });

  test('restart recovers only exact retained owner-open terminal', () async {
    final fence = LabL1DispatchFence(directory);
    expect(await fence.recoverOwnerOpen(), isFalse);
    await fence.beginOwnerOpen(role: 'sorted', requestId: request);
    final terminal = File('${directory.path}/platform_probe_$request.json');
    final receipt = jsonEncode(ownerTerminal('sorted', request));
    await terminal.writeAsString(receipt, flush: true);
    final restarted = LabL1DispatchFence(directory);
    expect(await restarted.recoverOwnerOpen(), isTrue);
    expect(await terminal.readAsString(), receipt);
    await restarted.requireClear();
    expect(await restarted.recoverOwnerOpen(), isFalse);
    await restarted.beginOwnerOpen(role: 'draw_order', requestId: '999');
  });

  test('restart retains owner marker for missing or untrusted terminal',
      () async {
    final fence = LabL1DispatchFence(directory);
    await fence.beginOwnerOpen(role: 'sorted', requestId: request);
    final marker = File('${directory.path}/l1-native-inflight.json');
    final before = await marker.readAsBytes();
    final terminal = File('${directory.path}/platform_probe_$request.json');
    final restarted = LabL1DispatchFence(directory);
    await expectLater(restarted.recoverOwnerOpen(), throwsA(unresolved()));
    for (final invalid in <String>[
      '{',
      '[]',
      List<String>.filled(4097, 'x').join(),
      jsonEncode(ownerTerminal('draw_order', request)),
      jsonEncode(ownerTerminal('sorted', '999')),
      jsonEncode({...ownerTerminal('sorted', request), 'status': 'running'}),
      jsonEncode({...ownerTerminal('sorted', request), 'status': 'failure'}),
      jsonEncode({...ownerTerminal('sorted', request), 'status': 'process_exit'}),
      jsonEncode({...ownerTerminal('sorted', request), 'stage': 'PLATFORM_RENDERER_OPEN_OK'}),
    ]) {
      await terminal.writeAsString(invalid, flush: true);
      await expectLater(restarted.recoverOwnerOpen(), throwsA(unresolved()));
      expect(await marker.readAsBytes(), before);
    }
    await terminal.delete();
    final outside = File('${directory.path}/outside.json');
    await outside.writeAsString(jsonEncode(ownerTerminal('sorted', request)));
    await Link(terminal.path).create(outside.path);
    await expectLater(restarted.recoverOwnerOpen(), throwsA(unresolved()));
    expect(await marker.readAsBytes(), before);
  });

  test('restart recovery never consumes legacy export marker', () async {
    final fence = LabL1DispatchFence(directory);
    await fence.begin(firstPage: 1, requestId: request, pdfSha256: sha);
    final marker = File('${directory.path}/l1-native-inflight.json');
    final before = await marker.readAsBytes();
    await File('${directory.path}/platform_probe_$request.json')
        .writeAsString(jsonEncode(ownerTerminal('sorted', request)));
    expect(await LabL1DispatchFence(directory).recoverOwnerOpen(), isFalse);
    expect(await marker.readAsBytes(), before);
    await expectLater(fence.requireClear(), throwsA(unresolved()));
  });

  test('terminal verified completion permits later dispatch', () async {
    final fence = LabL1DispatchFence(directory);
    await fence.requireClear();
    await fence.begin(firstPage: 1, requestId: request, pdfSha256: sha);
    await fence.complete(firstPage: 1, requestId: request, pdfSha256: sha);
    await fence.requireClear();
    await fence.begin(
      firstPage: 5,
      requestId: '1234567890123457',
      pdfSha256: sha,
    );
    await expectLater(fence.requireClear(), throwsA(unresolved()));
  });

  test('draw page recovery rejects mismatched or incomplete terminal', () async {
    final fence = LabL1DispatchFence(directory);
    await fence.beginDrawPage(page: 77000, requestId: request, pdfSha256: sha);
    final restarted = LabL1DispatchFence(directory);
    final terminal = File('${directory.path}/platform_probe_$request.json');
    await expectLater(restarted.recoverOwnerOpen(), throwsA(unresolved()));
    final receipt = <String, dynamic>{
      'request_id': request,
      'status': 'complete',
      'stage': 'L1_OWNER_DRAW_PAGE_COMPLETE',
      'role': 'draw_order',
      'page': 77000,
      'page_count': 77000,
      'pages_read': 1,
      'pdf_sha256': sha,
      'authority': 'LAB_OWNER_ATTESTED_BYTES_ONLY',
      'global_not_win': 'HOLD',
      'tokens': List.generate(50, (i) => 'AB${i.toString().padLeft(8, '0')}'),
    };
    for (final invalid in <String, dynamic>{
      'status': 'running',
      'page': 1,
      'role': 'sorted',
      'pdf_sha256': 'wrong',
      'global_not_win': 'PASS',
      'pages_read': 0,
      'tokens': List.filled(50, 'AB00000000'),
      'stage': 'PLATFORM_RENDERER_OPEN_OK',
      'request_id': '999',
      'authority': 'unknown',
    }.entries) {
      await terminal.writeAsString(jsonEncode({...receipt, invalid.key: invalid.value}));
      await expectLater(restarted.recoverOwnerOpen(), throwsA(unresolved()));
      await expectLater(restarted.requireClear(), throwsA(unresolved()));
    }
    await terminal.writeAsString(jsonEncode(receipt));
    expect(await restarted.recoverOwnerOpen(), isTrue);
    await restarted.requireClear();
  });
  Map<String, dynamic> pinnedDrawReceipt(int page) => <String, dynamic>{
    'request_id': request,
    'status': 'complete',
    'stage': 'L1_OWNER_DRAW_PAGE_COMPLETE',
    'role': 'draw_order',
    'page': page,
    'page_count': 77000,
    'pages_read': 1,
    'pdf_sha256': LabL1DispatchFence.mayJuneDrawSha256,
    'authority': 'LAB_OWNER_ATTESTED_BYTES_ONLY',
    'global_not_win': 'HOLD',
    'tokens': List.generate(50, (i) => 'AB${i.toString().padLeft(8, '0')}'),
  };

  test('draw UI boundary reserves pinned marker before exposing tokens', () async {
    final fence = LabL1DispatchFence(directory);
    final tokens = await fence.runDrawPage(
      page: 77000, requestId: request, dispatch: (reserve) async {
        await reserve();
        await expectLater(fence.requireClear(), throwsA(unresolved()));
        final marker = jsonDecode(await File(
          '${directory.path}/l1-native-inflight.json').readAsString()) as Map;
        expect(marker['pdf_sha256'], LabL1DispatchFence.mayJuneDrawSha256);
        expect(marker['page'], 77000);
        return pinnedDrawReceipt(77000);
      },
    );
    expect(tokens.length, 50);
    expect(tokens.first, 'AB00000000');
    await fence.requireClear();
  });

  test('draw UI boundary rejects missing reservation or wrong receipt', () async {
    final fence = LabL1DispatchFence(directory);
    await expectLater(fence.runDrawPage(
      page: 1, requestId: request,
      dispatch: (_) async => pinnedDrawReceipt(1),
    ), throwsA(unresolved()));
    await expectLater(fence.runDrawPage(
      page: 1, requestId: request, dispatch: (reserve) async {
        await reserve();
        return {...pinnedDrawReceipt(1), 'pdf_sha256': sha};
      },
    ), throwsA(unresolved()));
    await expectLater(fence.requireClear(), throwsA(unresolved()));
  });

  test('draw UI boundary never dispatches invalid page or unresolved marker', () async {
    final fence = LabL1DispatchFence(directory);
    var calls = 0;
    Future<Map<String, dynamic>> dispatch(Future<void> Function() reserve) async {
      calls++;
      return pinnedDrawReceipt(1);
    }
    await expectLater(fence.runDrawPage(
      page: 77001, requestId: request, dispatch: dispatch,
    ), throwsArgumentError);
    await fence.beginOwnerOpen(role: 'sorted', requestId: request);
    await expectLater(fence.runDrawPage(
      page: 1, requestId: request, dispatch: dispatch,
    ), throwsA(unresolved()));
    expect(calls, 0);
  });

  Map<String, dynamic> sortedReceipt({bool matched = true}) =>
      <String, dynamic>{
        'request_id': request,
        'status': 'complete',
        'stage': 'L1_OWNER_SORTED_SEARCH_COMPLETE',
        'role': 'sorted',
        'candidate': 'AB00000001',
        'page_count': 77000,
        'pages_read': 17,
        'pdf_sha256': LabL1DispatchFence.mayJuneSortedSha256,
        'authority': 'LAB_OWNER_ATTESTED_BYTES_ONLY',
        'global_not_win': 'HOLD',
        'matched': matched,
        'matched_page': matched ? 1 : null,
        'returned_token': matched ? 'AB00000001' : null,
        'tokens': matched
            ? List.generate(50, (i) => 'AB${i.toString().padLeft(8, '0')}')
            : <String>[],
      };

  test('V4 sorted restart recovers exact positive or sampled miss HOLD', () async {
    for (final matched in [true, false]) {
      final fence = LabL1DispatchFence(directory);
      final terminal = File('${directory.path}/platform_probe_$request.json');
      await fence.beginSortedSearch(candidate: 'AB00000001', requestId: request);
      final restarted = LabL1DispatchFence(directory);
      await expectLater(restarted.requireClear(), throwsA(unresolved()));
      await expectLater(restarted.beginDrawPage(
        page: 1, requestId: request, pdfSha256: sha,
      ), throwsA(unresolved()));
      final receipt = jsonEncode(sortedReceipt(matched: matched));
      await terminal.writeAsString(receipt);
      expect(await restarted.recoverOwnerOpen(), isTrue);
      expect(await terminal.readAsString(), receipt);
      await restarted.requireClear();
      await terminal.delete();
    }
  });

  test('V4 retains marker for wrong identity, invalid positive or unsafe miss', () async {
    final fence = LabL1DispatchFence(directory);
    await fence.beginSortedSearch(candidate: 'AB00000001', requestId: request);
    final marker = File('${directory.path}/l1-native-inflight.json');
    final before = await marker.readAsBytes();
    final terminal = File('${directory.path}/platform_probe_$request.json');
    await expectLater(fence.recoverOwnerOpen(), throwsA(unresolved()));
    final valid = sortedReceipt();
    final miss = sortedReceipt(matched: false);
    for (final invalid in <Map<String, dynamic>>[
      {...valid, 'request_id': '999'},
      {...valid, 'role': 'draw_order'},
      {...valid, 'pdf_sha256': sha},
      {...valid, 'candidate': 'AB00000002'},
      {...valid, 'stage': 'L1_OWNER_DRAW_PAGE_COMPLETE'},
      {...valid, 'status': 'running'},
      {...valid, 'authority': 'unknown'},
      {...valid, 'global_not_win': 'PASS'},
      {...valid, 'page_count': 76999},
      {...valid, 'pages_read': 18},
      {...valid, 'pages_read': 0},
      {...valid, 'matched_page': 77001},
      {...valid, 'returned_token': 'AB00000002'},
      {...valid, 'tokens': List.filled(50, 'AB00000001')},
      {...valid, 'tokens': (valid['tokens'] as List).reversed.toList()},
      {...valid, 'tokens': (valid['tokens'] as List).sublist(1)},
      {...miss, 'matched_page': 1},
      {...miss, 'returned_token': 'AB00000001'},
      {...miss, 'tokens': valid['tokens']},
      {...miss}..remove('matched_page'),
    ]) {
      await terminal.writeAsString(jsonEncode(invalid));
      await expectLater(fence.recoverOwnerOpen(), throwsA(unresolved()));
      expect(await marker.readAsBytes(), before);
    }
    await terminal.writeAsString(jsonEncode(valid));
    expect(await fence.recoverOwnerOpen(), isTrue);
    await fence.requireClear();
  });

  test('V4 cannot reserve malformed candidate or clear with a different request', () async {
    final fence = LabL1DispatchFence(directory);
    await expectLater(fence.beginSortedSearch(
      candidate: 'AB0000001', requestId: request,
    ), throwsArgumentError);
    await fence.requireClear();
    await fence.beginSortedSearch(candidate: 'AB00000001', requestId: request);
    await expectLater(fence.completeSortedSearch(
      candidate: 'AB00000001', requestId: '999', result: sortedReceipt(),
    ), throwsA(unresolved()));
    await expectLater(fence.requireClear(), throwsA(unresolved()));
  });

  test('sorted UI boundary requires reservation and valid receipt before exposing result', () async {
    final fence = LabL1DispatchFence(directory);
    await expectLater(fence.runSortedSearch(
      candidate: 'AB00000001', requestId: request,
      dispatch: (_) async => sortedReceipt(),
    ), throwsA(unresolved()));
    await fence.requireClear();
    final result = await fence.runSortedSearch(
      candidate: 'AB00000001', requestId: request,
      dispatch: (reserve) async {
        await reserve();
        await expectLater(fence.requireClear(), throwsA(unresolved()));
        return sortedReceipt();
      },
    );
    expect(result['matched'], isTrue);
    expect(result['matched_page'], 1);
    expect((result['tokens'] as List).length, 50);
    await fence.requireClear();
    await expectLater(fence.runSortedSearch(
      candidate: 'AB00000001', requestId: request,
      dispatch: (reserve) async {
        await reserve();
        return {...sortedReceipt(), 'global_not_win': 'PASS'};
      },
    ), throwsA(unresolved()));
    await expectLater(fence.requireClear(), throwsA(unresolved()));
  });

  test('live sorted receipt refuses oversized data and symlink', () async {
    final fence = LabL1DispatchFence(directory);
    final terminal = File('${directory.path}/platform_probe_$request.json');
    await terminal.writeAsString(List.filled(4097, 'x').join());
    await expectLater(fence.readSortedReceipt(request), throwsA(unresolved()));
    await terminal.delete();
    final other = File('${directory.path}/other.json');
    await other.writeAsString(jsonEncode(sortedReceipt()));
    await Link(terminal.path).create(other.path);
    await expectLater(fence.readSortedReceipt(request), throwsA(unresolved()));
    await Link(terminal.path).delete();
    await terminal.writeAsString(jsonEncode(sortedReceipt(matched: false)));
    expect((await fence.readSortedReceipt(request))['matched'], isFalse);
  });

  test('same UI session correlates only matching validated full10 evidence', () {
    final session = LabL1MayJuneEvidenceSession();
    final tokens = List<String>.generate(50,
        (i) => 'AB${i.toString().padLeft(8, '0')}');
    final receipt = sortedReceipt();
    expect(session.correlateSorted(candidate: 'AB00000001',
        requestId: request, result: receipt), isNull);
    session.recordDraw(page: 77000, requestId: '999', tokens: tokens);
    tokens.clear(); // The session owns an immutable copy.
    final match = session.correlateSorted(candidate: 'AB00000001',
        requestId: request, result: receipt);
    expect(match?.drawPage, 77000);
    expect(match?.sortedPage, 1);
    expect(match?.drawRequestId, '999');
    expect(match?.sortedRequestId, request);
    expect(session.correlateSorted(candidate: 'AB00000002',
        requestId: request, result: receipt), isNull);
    expect(session.correlateSorted(candidate: 'AB00000001',
        requestId: '999', result: {...receipt, 'request_id': '999'}), isNull);
    expect(session.correlateSorted(candidate: 'AB00000001',
        requestId: request, result: sortedReceipt(matched: false)), isNull);
    expect(session.correlateSorted(candidate: 'AB00000001',
        requestId: request, result: {...receipt, 'pdf_sha256': sha}), isNull);
    expect(LabL1MayJuneEvidenceSession().correlateSorted(
        candidate: 'AB00000001', requestId: request, result: receipt), isNull);
    session.clearDraw();
    expect(session.correlateSorted(candidate: 'AB00000001',
        requestId: request, result: receipt), isNull);
  });

}
