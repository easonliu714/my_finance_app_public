import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('pdf_text');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const id = '777777';
  const target = 'EJ00000471';
  late Directory lab;
  late File sorted, marker, receipt;
  late LabL1DispatchFence fence;
  late int calls;
  setUp(() async {
    lab = await Directory.systemTemp.createTemp('v7_gap_');
    sorted = await File('${lab.path}/sorted.pdf').writeAsString('synthetic');
    marker = File('${lab.path}/l1-native-inflight.json');
    receipt = File('${lab.path}/platform_probe_$id.json');
    fence = LabL1DispatchFence(lab);
    calls = 0;
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await lab.delete(recursive: true);
  });
  Future<LabSepOctGapResult> dispatch() => fence.dispatchSepOctGap(
    candidate: target, requestId: id, sortedSource: sorted,
    channel: channel, timeout: const Duration(seconds: 1),
    pollInterval: const Duration(milliseconds: 5));
  Future<Map<String,dynamic>> complete() async {
    final record = jsonDecode(await marker.readAsString()) as Map<String,dynamic>;
    final tokens = <String>[
      ...List.generate(31, (i) => 'EJ${(440+i).toString().padLeft(8,'0')}'),
      ...List.generate(19, (i) => 'EJ${(2358+i).toString().padLeft(8,'0')}'),
    ];
    return <String,dynamic>{...record,
      'status':'complete','stage':'L1_SEP_OCT_SORTED_GAP_COMPLETE',
      'authority':'LAB_BOUNDED_INTERIOR_GAP_ONLY','global_not_win':'HOLD',
      'renderer_closed':true,'lease_released':true,
      'sorted_page':1,'sorted_pages_read':16,
      'lower_token':'EJ00000470','upper_token':'EJ00002358','sorted_tokens':tokens,
    };
  }
  test('V7 dispatches only sorted PDF and returns bounded gap', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      expect(call.arguments, <String,Object?>{
        'path': sorted.absolute.path, 'resultPath': receipt.absolute.path,
        'requestId': id, 'candidate':'LAB_SEP_OCT_SORTED_GAP:$target',
      });
      expect(await marker.exists(), isTrue);
      await receipt.writeAsString('${jsonEncode(await complete())}\n');
      return true;
    });
    final result = await dispatch();
    expect(calls,1);
    expect(result.page,1);
    expect(result.reads,16);
    expect(result.lower,'EJ00000470');
    expect(result.upper,'EJ00002358');
    await fence.requireClear();
  });
  test('mismatched receipt and negative ACK retain same exclusive marker', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls++;
      final r = await complete();
      await receipt.writeAsString('${jsonEncode(<String,dynamic>{...r,'upper_token':'EJ00002359'})}\n');
      return true;
    });
    await expectLater(dispatch(),throwsStateError);
    final retained = await marker.readAsString();
    await expectLater(dispatch(),throwsStateError);
    expect(calls,1);
    expect(await marker.readAsString(),retained);
    await receipt.writeAsString('${jsonEncode(await complete())}\n');
    expect(await LabL1DispatchFence(lab).recoverOwnerOpen(),isTrue);
    expect(calls,1);
    await fence.requireClear();
  });
  test('legacy V6 unresolved prevents all V7 dispatch', () async {
    await fence.beginSepOctPositive(candidate:'EK00003000',drawPage:1,requestId:'123');
    messenger.setMockMethodCallHandler(channel, (_) async {calls++;return false;});
    await expectLater(dispatch(),throwsStateError);
    expect(calls,0);
    expect((jsonDecode(await marker.readAsString()) as Map)['version'],6);
  });
}
