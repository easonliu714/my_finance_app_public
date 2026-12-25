import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

const candidate = 'EK00003000';
const requestId = '123456789012345678901234';
// Synthetic wire golden, not native renderer evidence.
const markerGolden = '{"version":6,"operation":"sep_oct_dual_positive","period":"115-09-10","tier":"cloud-500","descriptor_version":"cloud500-source-v1","parser_version":"pdf-renderer-l1-v1","candidate":"EK00003000","draw_page":1,"request_id":"123456789012345678901234","draw_role":"DRAW_ORDER","draw_bytes":165808376,"draw_sha256":"fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1","sorted_role":"SORTED","sorted_bytes":135200171,"sorted_sha256":"bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005","page_count":87000}\n';
const receiptGolden = '{"version":6,"operation":"sep_oct_dual_positive","period":"115-09-10","tier":"cloud-500","descriptor_version":"cloud500-source-v1","parser_version":"pdf-renderer-l1-v1","candidate":"EK00003000","draw_page":1,"request_id":"123456789012345678901234","draw_role":"DRAW_ORDER","draw_bytes":165808376,"draw_sha256":"fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1","sorted_role":"SORTED","sorted_bytes":135200171,"sorted_sha256":"bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005","page_count":87000,"status":"complete","stage":"L1_SEP_OCT_DUAL_POSITIVE_COMPLETE","authority":"LAB_DIAGNOSTIC_ONLY","global_not_win":"HOLD","renderer_closed":true,"lease_released":true,"draw_pages_read":1,"sorted_page":2850,"sorted_pages_read":17,"draw_extraction_complete":true,"sorted_extraction_complete":true,"draw_tokens":["EK00003039","EK00003038","EK00003037","EK00003036","EK00003035","EK00003034","EK00003033","EK00003032","EK00003031","EK00003030","EK00003029","EK00003028","EK00003027","EK00003026","EK00003025","EK00003024","EK00003023","EK00003022","EK00003021","EK00003020","EK00003019","EK00003018","EK00003017","EK00003016","EK00003015","EK00003014","EK00003013","EK00003012","EK00003011","EK00003010","EK00003009","EK00003008","EK00003007","EK00003006","EK00003005","EK00003004","EK00003003","EK00003002","EK00003001","EK00003000","EK00002999","EK00002998","EK00002997","EK00002996","EK00002995","EK00002994","EK00002993","EK00002992","EK00002991","EK00002990"],"sorted_tokens":["EK00002990","EK00002991","EK00002992","EK00002993","EK00002994","EK00002995","EK00002996","EK00002997","EK00002998","EK00002999","EK00003000","EK00003001","EK00003002","EK00003003","EK00003004","EK00003005","EK00003006","EK00003007","EK00003008","EK00003009","EK00003010","EK00003011","EK00003012","EK00003013","EK00003014","EK00003015","EK00003016","EK00003017","EK00003018","EK00003019","EK00003020","EK00003021","EK00003022","EK00003023","EK00003024","EK00003025","EK00003026","EK00003027","EK00003028","EK00003029","EK00003030","EK00003031","EK00003032","EK00003033","EK00003034","EK00003035","EK00003036","EK00003037","EK00003038","EK00003039"]}\n';

void main() {
  late Directory lab;
  late File marker;
  late File receipt;
  late LabL1DispatchFence fence;
  setUp(() async {
    lab = await Directory.systemTemp.createTemp('lab_sep_oct_v6_');
    marker = File('${lab.path}/l1-native-inflight.json');
    receipt = File('${lab.path}/platform_probe_$requestId.json');
    fence = LabL1DispatchFence(lab);
  });
  tearDown(() async => lab.delete(recursive: true));
  Future<void> begin() => fence.beginSepOctPositive(
    candidate: candidate, drawPage: 1, requestId: requestId,
  );
  Future<void> complete() => fence.completeSepOctPositive(
    candidate: candidate, drawPage: 1, requestId: requestId,
  );

  test('V6 canonical marker and closed synthetic positive release exact reservation', () async {
    await begin();
    expect(await marker.readAsString(), markerGolden);
    await receipt.writeAsString(receiptGolden);
    await complete();
    await fence.requireClear();
    expect(await receipt.readAsString(), receiptGolden);
  });

  test('startup V6 exact receipt reconciles and never dispatches', () async {
    await begin();
    await receipt.writeAsString(receiptGolden);
    expect(await LabL1DispatchFence(lab).recoverOwnerOpen(), isTrue);
    await fence.requireClear();
  });

  test('old global V2 blocks V6 and V6 blocks old dispatch', () async {
    await fence.beginOwnerOpen(role: 'sorted', requestId: '22');
    final before = await marker.readAsString();
    await expectLater(begin(), throwsStateError);
    expect(await marker.readAsString(), before);
    // Fixture cleanup only; not a runtime recovery action.
    await marker.delete();
    await begin();
    await expectLater(fence.beginDualPositive(candidate: candidate,
      drawPage: 1, requestId: '23'), throwsStateError);
    expect(await marker.readAsString(), markerGolden);
  });

  test('missing or mismatched terminal stays HOLD without deleting marker', () async {
    await begin();
    await expectLater(complete(), throwsStateError);
    final base = jsonDecode(receiptGolden) as Map<String, dynamic>;
    for (final change in <String, dynamic>{
      'period': '115-05-06', 'version': 5, 'draw_role': 'SORTED',
      'draw_bytes': 135200171, 'draw_sha256': base['sorted_sha256'],
      'page_count': 77000, 'request_id': '2', 'status': 'running',
      'renderer_closed': false, 'lease_released': false,
      'candidate': 'EK00003001', 'sorted_page': 87001,
      'sorted_pages_read': 18, 'sorted_extraction_complete': false,
    }.entries) {
      final bad = <String, dynamic>{...base, change.key: change.value};
      await receipt.writeAsString('${jsonEncode(bad)}\n');
      await expectLater(complete(), throwsStateError);
      expect(await marker.readAsString(), markerGolden);
    }
  });

  test('reject duplicate/reordered/noncanonical marker or receipt and preexisting result', () async {
    await receipt.writeAsString(receiptGolden);
    await expectLater(begin(), throwsStateError);
    expect(await marker.exists(), isFalse);
    await receipt.delete();
    await begin();
    await marker.writeAsString(markerGolden.replaceFirst('"version":6',
      '"version":6,"version":6'));
    await expectLater(fence.requireSepOctReservation(
      candidate: candidate, drawPage: 1, requestId: requestId), throwsStateError);
    await marker.writeAsString(markerGolden);
    await receipt.writeAsString(receiptGolden.replaceFirst('"version":6',
      '"version":6,"version":6'));
    await expectLater(complete(), throwsStateError);
    expect(await marker.readAsString(), markerGolden);
  });
}
