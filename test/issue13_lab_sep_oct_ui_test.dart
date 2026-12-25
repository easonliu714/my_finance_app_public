import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_cloud500_diag_main.dart';

void main() {
  testWidgets('SepOct explicit action is disabled until selected pair verified',
      (tester) async {
    await tester.pumpWidget(Cloud500DiagnosticApp(
      testHooks: Cloud500DiagnosticTestHooks(initialize: () async {})));
    await tester.pumpAndSettle();
    final action = find.widgetWithText(FilledButton, '9–10 月雙 PDF 隔離正向診斷');
    await tester.scrollUntilVisible(action, 220,
      scrollable: find.byType(Scrollable).first);
    expect(tester.widget<FilledButton>(action).onPressed, isNull);
    expect(find.textContaining('115-09-10 診斷候選一致'), findsNothing);
  });
}
