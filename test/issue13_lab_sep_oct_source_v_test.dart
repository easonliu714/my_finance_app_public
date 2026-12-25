import 'dart:io';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_finance_app/issue13_lab_sep_oct_source.dart';
import 'package:my_finance_app/issue13_lab_l1_dispatch_fence.dart';

void main() {
  late Directory lab;
  final srcSorted = Platform.environment['LAB_C500_SORTED_PDF'];
  final srcDraw = Platform.environment['LAB_C500_DRAW_PDF'];
  final real = srcSorted != null && srcDraw != null;
  setUp(() async { lab = await Directory.systemTemp.createTemp('v_sep_oct_'); });
  tearDown(() async { await lab.delete(recursive: true); });
  File marker() => File('${lab.path}/l1-native-inflight.json');
  Future<LabSepOctPairCustody> verify(File s, File d) => LabSepOctPairCustody.verify(
    labDirectory: lab, sorted: s, draw: d);
  Matcher stateMessage(String text) => isA<StateError>().having((e) => e.message,'message',text);

  test('descriptor exact parity and no reused role namespace', () {
    expect(LabSepOctSource.sorted.role, LabSepOctRole.sorted);
    expect(LabSepOctSource.draw.role, LabSepOctRole.drawOrder);
    expect(LabSepOctSource.sorted.url, 'https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_sorted_AI_D.pdf');
    expect(LabSepOctSource.draw.url, 'https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_AI_D.pdf');
    expect(LabSepOctSource.descriptorVersion, 'cloud500-source-v1');
    expect(LabSepOctSource.sorted.namespace, '115-09-10_cloud-500_SORTED_bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005_cloud500-source-v1');
    expect(LabSepOctSource.draw.namespace, '115-09-10_cloud-500_DRAW_ORDER_fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1_cloud500-source-v1');
  });

  test('V1 legacy marker blocks source intake with exact bytes retained', () async {
    final fence = LabL1DispatchFence(lab);
    await fence.begin(firstPage: 1, requestId: '101', pdfSha256: 'f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571');
    final old = await marker().readAsBytes();
    expect(jsonDecode(utf8.decode(old))['version'], 1);
    await expectLater(verify(File('${lab.path}/absent1'), File('${lab.path}/absent2')), throwsA(stateMessage(LabL1DispatchFence.unresolved)));
    expect(await marker().readAsBytes(), old);
    expect(await fence.recoverOwnerOpen(), false);
    expect(await marker().readAsBytes(), old);
  });

  test('V5 dual marker survives restart and blocks all source intake', () async {
    final fence = LabL1DispatchFence(lab);
    await fence.beginDualPositive(candidate: 'AB12345678', drawPage: 1, requestId: '102');
    final old = await marker().readAsBytes();
    expect(jsonDecode(utf8.decode(old))['version'], 5);
    await expectLater(verify(File('${lab.path}/absent1'), File('${lab.path}/absent2')), throwsA(stateMessage(LabL1DispatchFence.unresolved)));
    await expectLater(LabL1DispatchFence(lab).recoverOwnerOpen(), throwsA(stateMessage(LabL1DispatchFence.unresolved)));
    expect(await marker().readAsBytes(), old);
  });

  test('torn and symlink marker stay untouched', () async {
    await marker().writeAsString('{');
    await expectLater(verify(File('${lab.path}/absent1'), File('${lab.path}/absent2')), throwsA(stateMessage(LabL1DispatchFence.unresolved)));
    expect(await marker().readAsString(), '{');
    await marker().delete();
    final target = await File('${lab.path}/sentinel').writeAsString('sentinel');
    final link = Link(marker().path);
    await link.create(target.path);
    await expectLater(verify(File('${lab.path}/absent1'), File('${lab.path}/absent2')), throwsA(stateMessage(LabL1DispatchFence.unresolved)));
    expect(await target.readAsString(), 'sentinel');
    expect(await FileSystemEntity.type(link.path, followLinks: false), FileSystemEntityType.link);
  });

  test('symlink source is rejected without touching global marker', () async {
    final original = await File('${lab.path}/origin.pdf').writeAsString('%PDF-\n%%EOF');
    final link = Link('${lab.path}/alias.pdf');
    await link.create(original.path);
    await expectLater(verify(File(link.path), original), throwsA(stateMessage('L1_SEP_OCT_SOURCE_NOT_REGULAR')));
    expect(await marker().exists(), false);
  });

  test('same inode different named files are rejected', () async {
    final original = await File('${lab.path}/origin.pdf').writeAsString('%PDF-\n%%EOF');
    final alias = File('${lab.path}/alias.pdf');
    final ln = await Process.run('ln', [original.path, alias.path]);
    expect(ln.exitCode, 0);
    await expectLater(verify(original, alias), throwsA(stateMessage('L1_SEP_OCT_SOURCE_ROLE_ALIAS')));
    expect(await marker().exists(), false);
  });

  test('actual official files accepted, no dispatch or terminal artifacts', () async {
    final result = await verify(File(srcSorted!),File(srcDraw!));
    expect(result, isA<LabSepOctPairCustody>());
    expect(await lab.list().isEmpty, true);
    expect(LabSepOctPairCustody.authority,'LAB_SEP_OCT_SOURCE_BYTES_ONLY');
    expect(LabSepOctPairCustody.renderer,'NOT_RUN');
    expect(LabSepOctPairCustody.globalNotWin,'HOLD');
  }, skip: !real, timeout: const Timeout(Duration(minutes: 3)));

  test('actual sorted bytes same length modified at one byte rejected', () async {
    final copy = await File(srcSorted!).copy('${lab.path}/mutated.pdf');
    final before = await copy.length();
    // Modify one byte in an isolated copy without changing length.
    final mutation = await Process.run('python3', ['-c', "import sys; p=sys.argv[1]; f=open(p,'r+b'); f.seek(1024); b=f.read(1); f.seek(1024); f.write(bytes([b[0]^1])); f.close()", copy.path]);
    expect(mutation.exitCode,0);
    expect(await copy.length(), before);
    await expectLater(verify(copy,File(srcDraw!)), throwsA(stateMessage('L1_SEP_OCT_SOURCE_BYTES_OR_SHA_MISMATCH')));
    expect(await marker().exists(), false);
  },skip: !real, timeout: const Timeout(Duration(minutes: 3)));
}
