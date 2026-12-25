import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:my_finance_app/issue13_cloud500_diag_main.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  final sortedPath = Platform.environment['LAB_C500_SORTED_PDF'];
  final drawPath = Platform.environment['LAB_C500_DRAW_PDF'];
  final actual = sortedPath != null && drawPath != null;
  const channel = MethodChannel('pdf_text');
  final actionFinder = find.widgetWithText(FilledButton,'9–10 月雙 PDF 隔離正向診斷');
  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(finder,180,scrollable:find.byType(Scrollable).first);
    await tester.pump();
    await Scrollable.ensureVisible(tester.element(finder),alignment:0.5);
    await tester.pump();
  }
  Future<void> waitStatus(WidgetTester tester, String expected) async {
    final wall=Stopwatch()..start();
    while(wall.elapsed<const Duration(seconds:15)) {
      await tester.pump(const Duration(milliseconds:50));
      await tester.runAsync(() async { await Future<void>.delayed(const Duration(milliseconds:10)); });
      await tester.pump();
      if(find.text(expected).evaluate().isNotEmpty) return;
    }
    fail('Startup state not observed: $expected');
  }
  Future<void> runAction(WidgetTester tester, Finder finder, List<String> logs,{bool succeeds=true}) async {
    await reveal(tester,finder);
    expect(finder.hitTestable(),findsOneWidget);
    final offset=logs.length;
    await tester.tap(finder);
    final wall=Stopwatch()..start();
    String? terminal;
    // Real PDF reads run outside fake clock; yield while driving UI.
    while(wall.elapsed<const Duration(seconds:180)) {
      await tester.pump(const Duration(milliseconds:50));
      await tester.runAsync(() async { await Future<void>.delayed(const Duration(milliseconds:1)); });
      await tester.pump();
      for(final line in logs.skip(offset)) {
        if(line.contains('ACTION_OK name=') || line.contains('ACTION_FAIL name=')) { terminal=line; break; }
      }
      if(terminal!=null) break;
    }
    expect(terminal,isNotNull,reason:'Action did not finish: ${logs.skip(offset).join(" | ")}');
    expect(terminal,contains(succeeds?'ACTION_OK name=':'ACTION_FAIL name='));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('actual source bytes UI -> canonical synthetic worker positive -> edit and mismatch sticky hold', (tester) async {
    final lab=await tester.runAsync(() async=>Directory.systemTemp.createTemp('v_sep_oct_ui_'));
    final root=lab!;
    addTearDown(()=>root.delete(recursive:true));
    final draw=File(drawPath!);
    final sorted=File(sortedPath!);
    final marker=File('${root.path}/l1-native-inflight.json');
    final log=<String>[];
    final calls=<String>[];
    final receipts=<File>[];
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel,(call) async {
      expect(call.method,'startPlatformPdfProbe');
      final args=Map<String,dynamic>.from(call.arguments as Map);
      calls.add(args['candidate'] as String);
      expect(args['path'],draw.absolute.path);
      expect(args['sorted_pdf_path'],sorted.absolute.path);
      expect(marker.existsSync(),true);
      final record=jsonDecode(marker.readAsStringSync()) as Map<String,dynamic>;
      expect(record['version'],6);
      expect(record['period'],'115-09-10');
      expect(record['request_id'],args['requestId']);
      final terminal=File(args['resultPath'] as String);
      expect(terminal.existsSync(),false);
      receipts.add(terminal);
      final tokens=List<String>.generate(50,(i)=>'EK${(2990+i).toString().padLeft(8,'0')}');
      final positive=calls.length==1;
      terminal.writeAsStringSync('${jsonEncode(<String,dynamic>{
        ...record,
        'status':'complete','stage':'L1_SEP_OCT_DUAL_POSITIVE_COMPLETE',
        'authority':'LAB_DIAGNOSTIC_ONLY','global_not_win':'HOLD',
        'renderer_closed':true,'lease_released':positive,
        'draw_pages_read':1,'sorted_page':2850,'sorted_pages_read':16,
        'draw_extraction_complete':true,'sorted_extraction_complete':true,
        'draw_tokens':tokens.reversed.toList(),'sorted_tokens':tokens,
      })}\n',flush:true);
      return true;
    });
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks:Cloud500DiagnosticTestHooks(
      initialize:() async{},labDirectory:root,pickSepOctPath:(isSorted) async=>isSorted?sorted.path:draw.path,
      writeLog:(line)async{log.add(line); debugPrint('V_UI_TRACE $line');},
    )));
    await waitStatus(tester,'就緒');
    await runAction(tester,find.text('選擇 9–10 月排序版 PDF'),log);
    await runAction(tester,find.text('選擇 9–10 月開獎順序版 PDF'),log);
    await runAction(tester,find.text('驗證 9–10 月雙 PDF'),log);
    expect(calls,isEmpty);
    final candidate=find.widgetWithText(TextField,'9–10 月完整發票號碼（2 英文＋8 數字）');
    await reveal(tester,candidate);
    await tester.enterText(candidate,'EK00003000');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await reveal(tester,actionFinder);
    expect(tester.widget<FilledButton>(actionFinder).onPressed,isNotNull);
    await runAction(tester,actionFinder,log);
    expect(calls,['LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:1']);
    expect(marker.existsSync(),false);
    expect(receipts.single.existsSync(),true);
    final positive=find.textContaining('115-09-10 診斷候選一致 EK00003000');
    await reveal(tester,positive);
    expect(positive,findsOneWidget);
    expect(find.textContaining('尚非正式中獎判定／global NOT_WIN HOLD'),findsWidgets);
    // Edit input clears old UI evidence. Reverify original actual bytes before new dispatch.
    await Scrollable.ensureVisible(tester.element(candidate),alignment:0.5);
    await tester.pump();
    await tester.enterText(candidate,'EK00003001');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    expect(find.textContaining('115-09-10 診斷候選一致'),findsNothing);
    await runAction(tester,actionFinder,log,succeeds:false);
    expect(calls,['LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:1','LAB_SEP_OCT_DUAL_POSITIVE:EK00003001:1']);
    expect(marker.existsSync(),true);
    expect(receipts.length,2);
    final held=marker.readAsBytesSync();
    await reveal(tester,actionFinder);
    expect(tester.widget<FilledButton>(actionFinder).onPressed,isNull);
    await tester.tap(actionFinder);
    await tester.pump();
    expect(calls.length,2);
    expect(marker.readAsBytesSync(),held);
    expect(find.textContaining('115-09-10 診斷候選一致'),findsNothing);
  },skip:!actual,timeout:const Timeout(Duration(minutes:10)));

  testWidgets('startup retained V6 marker without receipt blocks new action and never dispatches', (tester) async {
    final lab=await tester.runAsync(() async=>Directory.systemTemp.createTemp('v_sep_oct_startup_'));
    final root=lab!;
    addTearDown(()=>root.delete(recursive:true));
    await tester.runAsync(() async {
      await LabL1DispatchFence(root).beginSepOctPositive(candidate:'EK00003000',drawPage:1,requestId:'4422');
    });
    final marker=File('${root.path}/l1-native-inflight.json');
    final original=marker.readAsBytesSync();
    final messenger=TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var calls=0;
    messenger.setMockMethodCallHandler(channel,(_)async{calls++;return false;});
    addTearDown(()=>messenger.setMockMethodCallHandler(channel,null));
    await tester.pumpWidget(Cloud500DiagnosticApp(testHooks:Cloud500DiagnosticTestHooks(
      initialize:() async{},labDirectory:root,writeLog:(_)async{},
    )));
    await waitStatus(tester,'L1_NATIVE_RECOVERY_HOLD');
    await reveal(tester,actionFinder);
    expect(tester.widget<FilledButton>(actionFinder).onPressed,isNull);
    await tester.tap(actionFinder);
    await tester.pump();
    expect(calls,0);
    expect(marker.readAsBytesSync(),original);
    expect(find.textContaining('115-09-10 診斷候選一致'),findsNothing);
  });
}
