import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('pdf_text');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const candidate = 'EK00003000';
  const id = '777123';
  late Directory lab;
  late File draw;
  late File sorted;
  late File marker;
  late File terminal;
  late LabL1DispatchFence fence;
  late int dispatches;

  setUp(() async {
    lab = await Directory.systemTemp.createTemp('lab_sep_oct_dispatch_');
    draw = await File('${lab.path}/draw.pdf').writeAsString('draw fixture');
    sorted = await File('${lab.path}/sorted.pdf').writeAsString('sorted fixture');
    marker = File('${lab.path}/l1-native-inflight.json');
    terminal = File('${lab.path}/platform_probe_$id.json');
    fence = LabL1DispatchFence(lab);
    dispatches = 0;
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await lab.delete(recursive: true);
  });

  Future<LabSepOctPositiveResult> dispatch({Duration timeout = const Duration(seconds: 1)}) =>
      fence.dispatchSepOctPositive(candidate: candidate, drawPage: 1, requestId: id,
        drawSource: draw, sortedSource: sorted, channel: channel,
        timeout: timeout, pollInterval: const Duration(milliseconds: 5));

  Future<Map<String, dynamic>> receipt() async {
    final record = jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
    final tokens = List<String>.generate(50,
      (i) => 'EK${(2990 + i).toString().padLeft(8, '0')}');
    return <String, dynamic>{
      ...record,
      'status': 'complete',
      'stage': 'L1_SEP_OCT_DUAL_POSITIVE_COMPLETE',
      'authority': 'LAB_DIAGNOSTIC_ONLY',
      'global_not_win': 'HOLD',
      'renderer_closed': true,
      'lease_released': true,
      'draw_pages_read': 1,
      'sorted_page': 2850,
      'sorted_pages_read': 16,
      'draw_extraction_complete': true,
      'sorted_extraction_complete': true,
      'draw_tokens': tokens.reversed.toList(),
      'sorted_tokens': tokens,
    };
  }

  void exactCall(MethodCall call) {
    dispatches++;
    expect(call.method, 'startPlatformPdfProbe');
    expect(call.arguments, <String, Object?>{
      'path': draw.absolute.path,
      'sorted_pdf_path': sorted.absolute.path,
      'resultPath': terminal.absolute.path,
      'requestId': id,
      'candidate': 'LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:1',
    });
  }

  test('one explicit V6 dispatch, retained canonical completion before positive result', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      exactCall(call);
      expect(await marker.exists(), isTrue);
      final result = await receipt();
      await terminal.writeAsString(jsonEncode(<String, dynamic>{
        'request_id': id, 'status': 'running', 'stage': 'L1_SEP_OCT_SORTED_READ',
      }));
      // Synthetic worker heartbeat then exact retained terminal.
      unawaited(Future<void>.delayed(const Duration(milliseconds: 20), () async {
        final pending = File('${terminal.path}.part');
        await pending.writeAsString('${jsonEncode(result)}\n');
        await pending.rename(terminal.path);
      }));
      return true;
    });
    final result = await dispatch();
    expect(dispatches, 1);
    expect(result.candidate, candidate);
    expect(result.drawPage, 1);
    expect(result.sortedPage, 2850);
    expect(result.sortedPagesRead, 16);
    await fence.requireClear();
    expect(await terminal.exists(), isTrue);
  });

  test('negative dispatch ACK retains marker, no auto or manual repeat', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      exactCall(call);
      return false;
    });
    await expectLater(dispatch(), throwsStateError);
    final before = await marker.readAsString();
    await expectLater(dispatch(), throwsStateError);
    expect(dispatches, 1);
    expect(await marker.readAsString(), before);
    await expectLater(LabL1DispatchFence(lab).recoverOwnerOpen(), throwsStateError);
    expect(dispatches, 1);
  });

  test('timeout without result remains sticky HOLD, late exact recovery never redispatches', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      exactCall(call);
      return true;
    });
    await expectLater(dispatch(timeout: const Duration(milliseconds: 35)), throwsStateError);
    expect(await marker.exists(), isTrue);
    expect(dispatches, 1);
    await terminal.writeAsString('${jsonEncode(await receipt())}\n');
    expect(await LabL1DispatchFence(lab).recoverOwnerOpen(), isTrue);
    await fence.requireClear();
    expect(dispatches, 1);
  });

  test('failed, stale or noncanonical terminal cannot release reservation', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      exactCall(call);
      final result = await receipt();
      await terminal.writeAsString('${jsonEncode(<String, dynamic>{
        ...result, 'renderer_closed': false,
      })}\n');
      return true;
    });
    await expectLater(dispatch(), throwsStateError);
    expect(dispatches, 1);
    final before = await marker.readAsString();
    final result = await receipt();
    for (final raw in <String>[
      jsonEncode(<String, dynamic>{...result, 'request_id': 'stale'}),
      '${jsonEncode(<String, dynamic>{...result, 'status': 'failure'})}\n',
      jsonEncode(result),
    ]) {
      await terminal.writeAsString(raw);
      await expectLater(fence.recoverOwnerOpen(), throwsStateError);
      expect(await marker.readAsString(), before);
    }
  });

  test('preexisting receipt and same-file roles block before native call', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      exactCall(call);
      return false;
    });
    await terminal.writeAsString('old');
    await expectLater(dispatch(), throwsStateError);
    expect(await terminal.readAsString(), 'old');
    await terminal.delete();
    await expectLater(fence.dispatchSepOctPositive(
      candidate: candidate, drawPage: 1, requestId: id, drawSource: draw,
      sortedSource: draw, channel: channel,
    ), throwsStateError);
    expect(dispatches, 0);
    expect(await marker.exists(), isFalse);
  });
}
