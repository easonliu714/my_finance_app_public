import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel=MethodChannel('pdf_text');
  final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const q='EJ00000471',id='222222222222222222222222';
  late Directory lab;
  late File marker,receipt,sorted;
  late LabL1DispatchFence fence;
  final tokens=<String>[
    ...List.generate(31,(i)=>'EJ${(440+i).toString().padLeft(8,'0')}'),
    ...List.generate(19,(i)=>'EJ${(2358+i).toString().padLeft(8,'0')}'),
  ];
  setUp(()async{
    lab=await Directory.systemTemp.createTemp('v-v7-wire-');
    marker=File('${lab.path}/l1-native-inflight.json');
    receipt=File('${lab.path}/platform_probe_$id.json');
    sorted=await File('${lab.path}/sorted.pdf').writeAsString('synthetic');
    fence=LabL1DispatchFence(lab);
  });
  tearDown(()async{
    messenger.setMockMethodCallHandler(channel,null);
    await lab.delete(recursive:true);
  });
  Future<void> begin()=>fence.beginSepOctGap(candidate:q,requestId:id);
  Future<LabSepOctGapResult> complete()=>fence.completeSepOctGap(candidate:q,requestId:id);
  Future<LabSepOctGapResult> dispatch({Duration timeout=const Duration(seconds:1)})=>fence.dispatchSepOctGap(
    candidate:q,requestId:id,sortedSource:sorted,channel:channel,
    timeout:timeout,pollInterval:const Duration(milliseconds:5));
  Future<Map<String,dynamic>> good()async=>{
    ...jsonDecode(await marker.readAsString()) as Map<String,dynamic>,
    'status':'complete','stage':'L1_SEP_OCT_SORTED_GAP_COMPLETE',
    'authority':'LAB_BOUNDED_INTERIOR_GAP_ONLY','global_not_win':'HOLD',
    'renderer_closed':true,'lease_released':true,'sorted_page':1,'sorted_pages_read':16,
    'lower_token':'EJ00000470','upper_token':'EJ00002358','sorted_tokens':tokens,
  };
  Future<void> put(Map<String,dynamic> v)=>receipt.writeAsString('${jsonEncode(v)}\n');
  test('exact marker, extra fields and typed or role mismatch never recover',()async{
    await begin();
    final original=await marker.readAsString();
    final valid=await good();
    await put(valid);
    for(final bad in [
      original.replaceFirst('"version":7','"version":7.0'),
      original.replaceFirst('"version":7','"version":7,"extra":0'),
      original.replaceFirst('"sorted_role":"SORTED"','"sorted_role":"DRAW_ORDER"'),
      original.replaceFirst('"sorted_bytes":135200171','"sorted_bytes":135200171.0'),
      original.replaceFirst('"version":7','"version": 7'),
      original.replaceFirst('"period":"115-09-10"','"period":"115-05-06"'),
    ]){
      await marker.writeAsString(bad);
      await expectLater(fence.recoverOwnerOpen(),throwsStateError);
      expect(await marker.readAsString(),bad);
    }
    await marker.writeAsString(original);
    expect(await fence.recoverOwnerOpen(),true);
    expect(await marker.exists(),false);
  });
  test('nonadjacent, forged identity, global negative or malformed page cannot clear',()async{
    await begin();
    final original=await marker.readAsString();
    final valid=await good();
    for(final bad in <Map<String,dynamic>>[
      {...valid,'lower_token':'EJ00000469'},
      {...valid,'upper_token':'EJ00002359'},
      {...valid,'sorted_page':87001},
      {...valid,'sorted_pages_read':18},
      {...valid,'sorted_page':1.0},
      {...valid,'lease_released':false},
      {...valid,'global_not_win':'NOT_WIN'},
      {...valid,'authority':'FORMAL_PRIZE'},
      {...valid,'sorted_tokens':tokens.reversed.toList()},
      {...valid,'sorted_tokens':[...tokens.take(49),tokens.first]},
      {...valid,'sorted_tokens':[...tokens.take(31),q,...tokens.skip(32)]},
      {...valid,'draw_sha256':'unrelated'},
    ]){
      await put(bad);
      await expectLater(complete(),throwsStateError);
      expect(await marker.readAsString(),original);
    }
    await put(valid);
    final result=await complete();
    expect(result.lower,'EJ00000470');
    expect(result.upper,'EJ00002358');
    expect(await marker.exists(),false);
  });
  test('timeout or wrong running request sticky hold; restart exact late result never redispatches',()async{
    var calls=0;
    messenger.setMockMethodCallHandler(channel,(call)async{
      calls++;
      expect(call.method,'startPlatformPdfProbe');
      expect(call.arguments['candidate'],'LAB_SEP_OCT_SORTED_GAP:$q');
      expect((call.arguments as Map).containsKey('sorted_pdf_path'),false);
      return true;
    });
    await expectLater(dispatch(timeout:const Duration(milliseconds:40)),throwsStateError);
    expect(calls,1);
    final held=await marker.readAsBytes();
    await expectLater(dispatch(),throwsStateError);
    expect(await marker.readAsBytes(),held);
    expect(calls,1);
    await put(await good());
    expect(await LabL1DispatchFence(lab).recoverOwnerOpen(),true);
    expect(calls,1);
    await expectLater(dispatch(),throwsStateError); // retained old terminal
    expect(await marker.exists(),false);
    expect(calls,1);
  });
  test('V7 unresolved blocks V6 and V6 unresolved blocks V7 without overwrites',()async{
    await begin();
    final before=await marker.readAsBytes();
    await expectLater(fence.beginSepOctPositive(candidate:'EK00003000',drawPage:1,requestId:'18'),throwsStateError);
    expect(await marker.readAsBytes(),before);
    await marker.delete(); // isolated fixture only
    await fence.beginSepOctPositive(candidate:'EK00003000',drawPage:1,requestId:'18');
    final old=await marker.readAsBytes();
    await expectLater(begin(),throwsStateError);
    expect(await marker.readAsBytes(),old);
  });
}
