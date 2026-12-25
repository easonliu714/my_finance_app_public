import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_finance_app/issue13_cloud500_diag_main.dart';

void main() {
  final path=Platform.environment['LAB_C500_SORTED_PDF'];
  const channel=MethodChannel('pdf_text');
  const q='EJ00000471';
  final gapButton=find.widgetWithText(FilledButton,'9–10 月排序版區間診斷（僅排序 PDF）');
  final positiveButton=find.widgetWithText(FilledButton,'9–10 月雙 PDF 隔離正向診斷');
  Future<void> reveal(WidgetTester tester, Finder finder)async{
    await tester.scrollUntilVisible(finder,180,scrollable:find.byType(Scrollable).first);
    await tester.pump();
    await Scrollable.ensureVisible(tester.element(finder),alignment:0.5);
    await tester.pump();
  }
  Future<void> waitStatus(WidgetTester tester,String expected)async{
    final wall=Stopwatch()..start();
    while(wall.elapsed<const Duration(seconds:15)){
      await tester.pump(const Duration(milliseconds:50));
      await tester.runAsync(()async{await Future<void>.delayed(const Duration(milliseconds:2));});
      if(find.text(expected).evaluate().isNotEmpty)return;
    }
    fail('Startup not observed $expected');
  }
  Future<void> runAction(WidgetTester tester,Finder finder,List<String> logs)async{
    await reveal(tester,finder);
    final offset=logs.length;
    expect(finder.hitTestable(),findsOneWidget);
    await tester.tap(finder);
    final wall=Stopwatch()..start();
    while(wall.elapsed<const Duration(minutes:3)){
      await tester.pump(const Duration(milliseconds:50));
      await tester.runAsync(()async{await Future<void>.delayed(const Duration(milliseconds:2));});
      await tester.pump();
      for(final line in logs.skip(offset)){
        if(line.contains('ACTION_FAIL name='))fail(line);
        if(line.contains('ACTION_OK name=')){await tester.pump();return;}
      }
    }
    fail('Action timeout ${logs.skip(offset).join(" | ")}');
  }

  testWidgets('actual sorted-only bytes UI action yields bounded synthetic gap without draw', (tester)async{
    final lab=(await tester.runAsync(()=>Directory.systemTemp.createTemp('v-v7-ui-')))!;
    addTearDown(()=>lab.delete(recursive:true));
    final marker=File('${lab.path}/l1-native-inflight.json');
    final logs=<String>[];
    var calls=0;
    var pickedDraw=0;
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel,(call)async{
      calls++;
      expect(call.method,'startPlatformPdfProbe');
      final args=Map<String,dynamic>.from(call.arguments as Map);
      expect(args['candidate'],'LAB_SEP_OCT_SORTED_GAP:$q');
      expect(args['path'],File(path!).absolute.path);
      expect(args.containsKey('sorted_pdf_path'),false);
      final record=jsonDecode(marker.readAsStringSync()) as Map<String,dynamic>;
      expect(record['version'],7);
      expect(record['request_id'],args['requestId']);
      final result=File(args['resultPath'] as String);
      expect(result.existsSync(),false);
      final tokens=<String>[
        ...List.generate(31,(i)=>'EJ${(440+i).toString().padLeft(8,'0')}'),
        ...List.generate(19,(i)=>'EJ${(2358+i).toString().padLeft(8,'0')}'),
      ];
      result.writeAsStringSync('${jsonEncode(<String,dynamic>{
        ...record,
        'status':'complete','stage':'L1_SEP_OCT_SORTED_GAP_COMPLETE',
        'authority':'LAB_BOUNDED_INTERIOR_GAP_ONLY','global_not_win':'HOLD',
        'renderer_closed':true,'lease_released':true,
        'sorted_page':1,'sorted_pages_read':16,
        'lower_token':'EJ00000470','upper_token':'EJ00002358','sorted_tokens':tokens,
      })}\n',flush:true);
      return true;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks:Cloud500DiagnosticTestHooks(
      initialize:()async{},labDirectory:lab,
      pickSepOctPath:(isSorted)async{if(!isSorted){pickedDraw++;return null;}return path;},
      writeLog:(line)async{logs.add(line);},
    )));
    await waitStatus(tester,'就緒');
    await runAction(tester,find.text('選擇 9–10 月排序版 PDF'),logs);
    final candidate=find.widgetWithText(TextField,'9–10 月完整發票號碼（2 英文＋8 數字）');
    await reveal(tester,candidate);
    await tester.enterText(candidate,q);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await reveal(tester,positiveButton);
    expect(tester.widget<FilledButton>(positiveButton).onPressed,isNull);
    await reveal(tester,gapButton);
    expect(tester.widget<FilledButton>(gapButton).onPressed,isNotNull);
    await runAction(tester,gapButton,logs);
    expect(calls,1);
    expect(pickedDraw,0);
    expect(marker.existsSync(),false);
    final result=find.textContaining('115-09-10 排序版有界區間診斷 EJ00000471');
    await reveal(tester,result);
    expect(result,findsOneWidget);
    expect(find.textContaining('EJ00000470 < EJ00000471 < EJ00002358'),findsOneWidget);
    expect(find.textContaining('非正式未中獎判定／global NOT_WIN HOLD'),findsOneWidget);
    expect(find.textContaining('115-09-10 診斷候選一致'),findsNothing);
  },skip:path==null,timeout:const Timeout(Duration(minutes:5)));
}
