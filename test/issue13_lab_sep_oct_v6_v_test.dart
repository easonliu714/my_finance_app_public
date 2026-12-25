import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  late Directory lab;
  late LabL1DispatchFence fence;
  late File marker;
  const candidate = 'EK00003000';
  const id = '123456789012345678901234';
  const oldSha = 'f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571';
  final tokens = List<String>.generate(50,(i) => 'EK${(2990+i).toString().padLeft(8,'0')}');
  setUp(() async {
    lab = await Directory.systemTemp.createTemp('v_sepoct_wire_');
    fence = LabL1DispatchFence(lab);
    marker = File('${lab.path}/l1-native-inflight.json');
  });
  tearDown(() async { await lab.delete(recursive:true); });
  File receipt() => File('${lab.path}/platform_probe_$id.json');
  Future<void> begin() => fence.beginSepOctPositive(candidate:candidate,drawPage:87000,requestId:id);
  Future<void> complete() => fence.completeSepOctPositive(candidate:candidate,drawPage:87000,requestId:id);

  Future<Map<String,dynamic>> closed() async => {
    ...jsonDecode(await marker.readAsString()) as Map<String,dynamic>,
    'status':'complete','stage':'L1_SEP_OCT_DUAL_POSITIVE_COMPLETE',
    'authority':'LAB_DIAGNOSTIC_ONLY','global_not_win':'HOLD',
    'renderer_closed':true,'lease_released':true,
    'draw_pages_read':1,'sorted_page':1,'sorted_pages_read':1,
    'draw_extraction_complete':true,'sorted_extraction_complete':true,
    'draw_tokens':tokens.reversed.toList(),'sorted_tokens':tokens
  };

  test('raw legacy V1 length boundary is enforced from same startup read', () async {
    await fence.begin(firstPage:1,requestId:'7',pdfSha256:oldSha);
    final base = (await marker.readAsString()).trim();
    final exactly512 = base.padRight(512);
    await marker.writeAsString(exactly512);
    expect(await fence.recoverOwnerOpen(), false);
    expect(await marker.readAsString(),exactly512);
    final oversized = base.padRight(513);
    await marker.writeAsString(oversized);
    await expectLater(fence.recoverOwnerOpen(),throwsStateError);
    expect(await marker.readAsString(),oversized);
  });

  test('legacy V5 unresolved and V6 stale receipt cannot be replayed', () async {
    await fence.beginDualPositive(candidate:candidate,drawPage:1,requestId:'18');
    final before = await marker.readAsBytes();
    await expectLater(begin(),throwsStateError);
    expect(await marker.readAsBytes(),before);
    await marker.delete(); // isolated fixture only
    await begin();
    final raw = '${jsonEncode(await closed())}\n';
    await receipt().writeAsString(raw);
    await complete();
    await fence.requireClear();
    await expectLater(complete(),throwsStateError);
    await expectLater(begin(),throwsStateError);
    expect(await marker.exists(),false);
    expect(await receipt().readAsString(),raw);
  });

  test('V6 canonical marker type/role/pin mismatch retained at recovery', () async {
    await begin();
    final original = await marker.readAsString();
    final valid = await closed();
    await receipt().writeAsString('${jsonEncode(valid)}\n');
    final examples = [
      original.replaceFirst('"version":6','"version":6.0'),
      original.replaceFirst('"draw_page":87000','"draw_page":87000.0'),
      original.replaceFirst('"draw_role":"DRAW_ORDER"','"draw_role":"SORTED"'),
      original.replaceFirst('"draw_bytes":165808376','"draw_bytes":135200171'),
      original.replaceFirst('"version":6','"version":6,"extra":0'),
      original.replaceFirst('"version":6','"version": 6')
    ];
    for (final bad in examples) {
      await marker.writeAsString(bad);
      await expectLater(LabL1DispatchFence(lab).recoverOwnerOpen(),throwsStateError);
      expect(await marker.readAsString(),bad);
    }
    await marker.writeAsString(original);
    expect(await fence.recoverOwnerOpen(),true);
  });

  test('V6 closed receipt exact schema and full tokens, rejects malformed type and miss', () async {
    await begin();
    final original = await marker.readAsString();
    final good = await closed();
    final variants = <Map<String,dynamic>>[
      {...good,'draw_page':87000.0},
      {...good,'sorted_pages_read':1.0},
      {...good,'lease_released':1},
      {...good,'sorted_tokens':tokens.reversed.toList()},
      {...good,'draw_tokens':tokens.take(49).toList()},
      {...good,'draw_tokens':[...tokens.take(49),tokens.first]},
      {...good,'draw_tokens':List.generate(50,(i)=>'AB${i.toString().padLeft(8,'0')}')},
      {...good,'global_not_win':'NOT_WIN'},
      {...good,'extra':false}
    ];
    for(final bad in variants) {
      await receipt().writeAsString('${jsonEncode(bad)}\n');
      await expectLater(complete(),throwsStateError);
      expect(await marker.readAsString(),original);
    }
    await receipt().writeAsString('${jsonEncode(good)}\n');
    await complete();
    expect(await marker.exists(),false);
  });
}
