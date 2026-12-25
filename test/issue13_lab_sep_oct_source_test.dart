import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_sep_oct_source.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  late Directory lab;
  setUp(() async {
    lab = await Directory.systemTemp.createTemp('lab_sep_oct_');
  });
  tearDown(() async => lab.delete(recursive: true));

  test('fixed role pins and distinct namespace preserve old period', () {
    expect(LabSepOctSource.period, '115-09-10');
    expect(LabSepOctSource.tier, 'cloud-500');
    expect(LabSepOctSource.pages, 87000);
    expect(LabSepOctSource.officialGroups, 4350000);
    expect(LabSepOctSource.sorted.bytes, 135200171);
    expect(LabSepOctSource.draw.bytes, 165808376);
    expect(LabSepOctSource.sorted.sha256,
        'bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005');
    expect(LabSepOctSource.draw.sha256,
        'fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1');
    expect(LabSepOctSource.sorted.namespace,
        isNot(LabSepOctSource.draw.namespace));
    expect(LabSepOctSource.sorted.namespace, contains('115-09-10_cloud-500_SORTED'));
    expect(LabSepOctSource.draw.namespace, contains('115-09-10_cloud-500_DRAW_ORDER'));
  });

  test('global unresolved old marker blocks before inspecting files, preserved', () async {
    final fence = LabL1DispatchFence(lab);
    await fence.beginOwnerOpen(role: 'sorted', requestId: '123');
    final marker = File('${lab.path}/l1-native-inflight.json');
    final before = await marker.readAsBytes();
    await expectLater(LabSepOctPairCustody.verify(
      labDirectory: lab, sorted: File('${lab.path}/missing1'),
      draw: File('${lab.path}/missing2'),
    ), throwsA(isA<StateError>().having((e) => e.message, 'message',
        LabL1DispatchFence.unresolved)));
    expect(await marker.readAsBytes(), before);
  });

  test('alias and short file cannot become a verified pair', () async {
    final a = await File('${lab.path}/a.pdf').writeAsString('%PDF-\n%%EOF');
    final b = await File('${lab.path}/b.pdf').writeAsString('%PDF-\n%%EOF');
    await expectLater(LabSepOctPairCustody.verify(
      labDirectory: lab, sorted: a, draw: a,
    ), throwsA(isA<StateError>().having((e) => e.message, 'message',
        'L1_SEP_OCT_SOURCE_ROLE_ALIAS')));
    await expectLater(LabSepOctPairCustody.verify(
      labDirectory: lab, sorted: a, draw: b,
    ), throwsA(isA<StateError>().having((e) => e.message, 'message',
        'L1_SEP_OCT_SOURCE_BYTES_MISMATCH')));
    await LabL1DispatchFence(lab).requireClear();
  });

  test('same-length invalid PDF digest rejected', () async {
    final a = File('${lab.path}/bad.pdf');
    final handle = await a.open(mode: FileMode.write);
    await handle.truncate(LabSepOctSource.sorted.bytes);
    await handle.close();
    final b = await File('${lab.path}/b.pdf').writeAsString('%PDF-\n%%EOF');
    await expectLater(LabSepOctPairCustody.verify(
      labDirectory: lab, sorted: a, draw: b,
    ), throwsA(isA<StateError>().having((e) => e.message, 'message',
        'L1_SEP_OCT_SOURCE_BYTES_OR_SHA_MISMATCH')));
    await LabL1DispatchFence(lab).requireClear();
  });

  final sorted = Platform.environment['LAB_C500_SORTED_PDF'];
  final draw = Platform.environment['LAB_C500_DRAW_PDF'];
  test('real official pair bytes only; no dispatch or prize authority', () async {
    await LabSepOctPairCustody.verify(
      labDirectory: lab, sorted: File(sorted!), draw: File(draw!),
    );
    expect(LabSepOctPairCustody.authority, 'LAB_SEP_OCT_SOURCE_BYTES_ONLY');
    expect(LabSepOctPairCustody.renderer, 'NOT_RUN');
    expect(LabSepOctPairCustody.globalNotWin, 'HOLD');
    await LabL1DispatchFence(lab).requireClear();
    await expectLater(LabSepOctPairCustody.verify(
      labDirectory: lab, sorted: File(draw), draw: File(sorted),
    ), throwsA(isA<StateError>().having((e) => e.message, 'message',
        'L1_SEP_OCT_SOURCE_BYTES_MISMATCH')));
  }, skip: sorted == null || draw == null);
}
