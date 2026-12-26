import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:my_finance_app/features/account/account_record.dart';
import 'package:my_finance_app/features/merchant/canonical_merchant_repository.dart';
import 'package:my_finance_app/features/transaction/reviewed_voice_save_fence.dart';
import 'package:my_finance_app/features/transaction/transaction_entry_page.dart';
import 'package:my_finance_app/features/voice/voice_speech_recognition.dart';
import 'package:my_finance_app/features/voice/voice_transaction_entry_page.dart';
import 'package:my_finance_app/features/voice/voice_transaction_parser.dart';

void main() {
  test('platform cancellation during initialize never starts native listen',
      () async {
    final speech = _DeferredPlatformSpeech();
    final port = PlatformVoiceSpeechRecognitionPort(speech: speech);
    final starting = port.start(
      onResult: (_, _) {},
      onStatus: (_) {},
      onError: (_) {},
    );
    await speech.initializeRequested.future;
    await port.cancel();
    speech.initializeGate.complete(true);
    expect((await starting).started, isFalse);
    expect(speech.localeRequests, 0);
    expect(speech.listenRequests, 0);
    expect(port.isListening, isFalse);
  });

  test('platform cancellation during locale discovery never starts native listen',
      () async {
    final speech = _DeferredPlatformSpeech();
    final port = PlatformVoiceSpeechRecognitionPort(speech: speech);
    final starting = port.start(
      onResult: (_, _) {},
      onStatus: (_) {},
      onError: (_) {},
    );
    await speech.initializeRequested.future;
    speech.initializeGate.complete(true);
    await speech.localeRequested.future;
    await port.cancel();
    speech.localeGate.complete(<LocaleName>[]);
    expect((await starting).started, isFalse);
    expect(speech.listenRequests, 0);
    expect(port.isListening, isFalse);
  });

  test('platform stop exception stays unconfirmed until a successful retry',
      () async {
    final speech = _DeferredPlatformSpeech();
    final port = PlatformVoiceSpeechRecognitionPort(speech: speech);
    final starting = port.start(
      onResult: (_, _) {},
      onStatus: (_) {},
      onError: (_) {},
    );
    await speech.initializeRequested.future;
    speech.initializeGate.complete(true);
    await speech.localeRequested.future;
    speech.localeGate.complete(<LocaleName>[]);
    expect((await starting).started, isTrue);
    speech.failStop = true;
    // Native may already report false even while stop itself fails.
    speech.nativeListening = false;
    await expectLater(port.stop(), throwsStateError);
    expect(port.isListening, isTrue);
    expect((await port.start(
      onResult: (_, _) {},
      onStatus: (_) {},
      onError: (_) {},
    )).started, isFalse);
    expect(speech.listenRequests, 1);
    speech.failStop = false;
    await port.stop();
    expect(port.isListening, isFalse);
  });

  test('platform stop completion with native listening stays unconfirmed',
      () async {
    final speech = _DeferredPlatformSpeech();
    final port = PlatformVoiceSpeechRecognitionPort(speech: speech);
    final starting = port.start(
      onResult: (_, _) {},
      onStatus: (_) {},
      onError: (_) {},
    );
    await speech.initializeRequested.future;
    speech.initializeGate.complete(true);
    await speech.localeRequested.future;
    speech.localeGate.complete(<LocaleName>[]);
    expect((await starting).started, isTrue);
    speech.keepNativeListeningOnStop = true;
    await port.stop();
    expect(port.isListening, isTrue);
    speech.keepNativeListeningOnStop = false;
    await port.stop();
    expect(port.isListening, isFalse);
  });

  for (final cancel in [true, false]) {
    test('late native listen is fenced and drained after ${cancel ? 'cancel' : 'stop'}',
        () async {
      final speech = _DeferredPlatformSpeech()..listenGate = Completer<void>();
      final port = PlatformVoiceSpeechRecognitionPort(speech: speech);
      final starting = port.start(
        onResult: (_, _) {},
        onStatus: (_) {},
        onError: (_) {},
      );
      await speech.initializeRequested.future;
      speech.initializeGate.complete(true);
      await speech.localeRequested.future;
      speech.localeGate.complete(<LocaleName>[]);
      await speech.listenRequested.future;

      final stopping = cancel ? port.cancel() : port.stop();
      await Future<void>.delayed(Duration.zero);
      expect(speech.nativeListening, isFalse);
      expect(port.isListening, isTrue);
      expect((await port.start(
        onResult: (_, _) {},
        onStatus: (_) {},
        onError: (_) {},
      )).started, isFalse);
      expect(speech.listenRequests, 1);

      // The native listen activates only after the first stop has returned.
      speech.listenGate!.complete();
      expect((await starting).started, isFalse);
      await stopping;
      expect(cancel ? speech.cancelRequests : speech.stopRequests, 2);
      expect(speech.nativeListening, isFalse);
      expect(port.isListening, isFalse);
    });
  }

  group('P4.19.7 deterministic transcript parser', () {
    const parser = VoiceTransactionParser();

    test('canonical sentence extracts safe accounting candidates', () {
      final candidate = parser.parse(
        VoiceTransactionEntryPage.exampleTranscript,
      );

      expect(candidate.intent, VoiceTransactionIntent.expense);
      expect(candidate.merchantCandidate, 'OK便利商店');
      expect(candidate.accountCandidate, '一卡通');
      expect(candidate.amount, 72);
      expect(candidate.items, hasLength(2));
      expect(candidate.items[0].name, '大熱拿');
      expect(candidate.items[0].quantity, 1);
      expect(candidate.items[1].name, '花生吐司');
      expect(candidate.items[1].quantity, 1);
      expect(candidate.warnings, isEmpty);
    });

    test('unknown or ambiguous accounting evidence fails closed', () {
      final candidate = parser.parse('昨天可能有買東西，金額不確定');

      expect(candidate.intent, VoiceTransactionIntent.unknown);
      expect(candidate.amount, isNull);
      expect(candidate.accountCandidate, isEmpty);
      expect(candidate.warnings, isNotEmpty);
    });

    test('formal reference matcher requires one deterministic match', () {
      expect(
        VoiceTransactionReferenceMatcher.matchUnique(
          '一卡通',
          const ['現金', '一卡通 Money'],
        ),
        '一卡通 Money',
      );
      expect(
        VoiceTransactionReferenceMatcher.matchUnique(
          '台新',
          const ['台新信用卡', '台新銀行'],
        ),
        isNull,
      );
      expect(
        VoiceTransactionReferenceMatcher.matchUnique(
          '不存在帳戶',
          const ['現金', '一卡通'],
        ),
        isNull,
      );
    });

    test('built-in transaction merchants share the same canonical matcher', () {
      expect(canonicalBuiltInTransactionMerchantNames, contains('OK便利商店'));
      expect(
        VoiceTransactionReferenceMatcher.matchUnique(
          'OK便利商店',
          canonicalBuiltInTransactionMerchantNames,
        ),
        'OK便利商店',
      );
      expect(
        VoiceTransactionReferenceMatcher.matchUnique(
          'OK 便利商店',
          canonicalBuiltInTransactionMerchantNames,
        ),
        'OK便利商店',
      );
    });

    test('platform speech contract waits for idle and guards silent partial reset', () {
      final source = File(
        'lib/features/voice/voice_speech_recognition.dart',
      ).readAsStringSync();

      expect(source, contains('_manualSessionActive'));
      expect(source, contains('_maxRestartAttempts = 6'));
      expect(source, contains('_segmentResetGap'));
      expect(source, contains('_shouldPromotePreviousPartial'));
      expect(source, contains('_scheduleRestart()'));
      expect(source, contains('_speech.isListening'));
      expect(source, contains('listenFor: const Duration(seconds: 60)'));
      expect(source, contains('pauseFor: const Duration(seconds: 30)'));
      expect(source, contains("normalized.contains('no_match')"));
      expect(source, contains("normalized.contains('busy')"));
      expect(source, contains("normalized.contains('error_client')"));
      expect(source, contains('Duration(milliseconds: 600)'));
      expect(source, contains('Duration(milliseconds: 2500)'));
      expect(source, contains("_onStatus?.call('restarting')"));
      expect(source, contains('if (!_manualSessionActive) return;'));
      expect(
        source,
        contains('語音服務持續忙碌，無法穩定恢復聆聽；目前文字已保留'),
      );
    });

    test('live transcript merge is monotonic across recognizer segment resets', () {
      final first = VoiceTransactionEntryPage.mergeLiveTranscript(
        '',
        '我在OK便利商店',
      );
      expect(first, '我在OK便利商店');

      final second = VoiceTransactionEntryPage.mergeLiveTranscript(
        first,
        '用一卡通',
      );
      expect(second, '我在OK便利商店，用一卡通');

      final third = VoiceTransactionEntryPage.mergeLiveTranscript(
        second,
        '用一卡通支付了72元',
      );
      expect(third, '我在OK便利商店，用一卡通支付了72元');
    });

    test('live transcript merge permits nearby hypothesis correction', () {
      expect(
        VoiceTransactionEntryPage.mergeLiveTranscript(
          '我在歐K便利商店',
          '我在OK便利商店',
        ),
        '我在OK便利商店',
      );
      expect(
        VoiceTransactionEntryPage.mergeLiveTranscript(
          '我在OK便利商店',
          '我在OK',
        ),
        '我在OK便利商店',
      );
    });
  });

  testWidgets('permission unavailable keeps editable text fallback', (tester) async {
    _useTallViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceTransactionEntryPage(
          speechPort: _UnavailableSpeechPort(),
          categoryOptionsOverride: const ['早餐'],
          merchantOptionsOverride: const ['OK便利商店'],
          accountRecordsOverride: const [AccountRecord(id: 'voice-wallet', name: '一卡通', type: AccountType.storedValue, initialBalance: 0, sortOrder: 10)],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.exampleKey));
    await tester.pump();
    expect(_transcriptText(tester), VoiceTransactionEntryPage.exampleTranscript);

    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();

    expect(_transcriptText(tester), VoiceTransactionEntryPage.exampleTranscript);
    expect(find.byKey(VoiceTransactionEntryPage.transcriptFieldKey), findsOneWidget);
    expect(find.textContaining('仍可直接輸入文字'), findsOneWidget);
  });

  testWidgets('successful fresh voice session clears pre-existing transcript',
      (tester) async {
    _useTallViewport(tester);
    final speech = _ControllableSpeechPort();
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceTransactionEntryPage(
          speechPort: speech,
          categoryOptionsOverride: const ['早餐'],
          merchantOptionsOverride: const ['OK便利商店'],
          accountRecordsOverride: const [AccountRecord(id: 'voice-wallet', name: '一卡通 Money', type: AccountType.eWallet, initialBalance: 0, sortOrder: 10)],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.exampleKey));
    await tester.pump();
    expect(_transcriptText(tester), VoiceTransactionEntryPage.exampleTranscript);
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.categoryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('早餐').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pumpAndSettle();
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);

    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();

    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsNothing);
    expect(speech.isListening, isTrue);
    expect(_transcriptText(tester), isEmpty);

    speech.emit('我在OK便利商店');
    await tester.pump();
    expect(_transcriptText(tester), '我在OK便利商店');
  });

  testWidgets('active voice callback reset cannot erase an earlier spoken segment',
      (tester) async {
    _useTallViewport(tester);
    final speech = _ControllableSpeechPort();
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceTransactionEntryPage(
          speechPort: speech,
          categoryOptionsOverride: const ['早餐'],
          merchantOptionsOverride: const ['OK便利商店'],
          accountRecordsOverride: const [AccountRecord(id: 'voice-wallet', name: '一卡通 Money', type: AccountType.eWallet, initialBalance: 0, sortOrder: 10)],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();
    expect(speech.isListening, isTrue);

    speech.emit('我在OK便利商店');
    await tester.pump();
    expect(_transcriptText(tester), '我在OK便利商店');

    // Reproduces the P4.19.7+446 real-device evidence: after a 2-3 second
    // pause Android can reset the recognition hypothesis and return only the
    // next phrase without the already displayed prefix.
    speech.emit('用一卡通');
    await tester.pump();
    expect(_transcriptText(tester), '我在OK便利商店，用一卡通');

    speech.emit('用一卡通支付了72元');
    await tester.pump();
    expect(_transcriptText(tester), '我在OK便利商店，用一卡通支付了72元');
    expect(speech.isListening, isTrue);
  });

  testWidgets('parse waits for stop and error callback cannot release busy fence',
      (tester) async {
    _useTallViewport(tester);
    final speech = _ControllableSpeechPort();
    final stopGate = Completer<void>();
    speech.stopGate = stopGate;
    await tester.pumpWidget(MaterialApp(
      home: VoiceTransactionEntryPage(
        speechPort: speech,
        categoryOptionsOverride: const ['早餐'],
        merchantOptionsOverride: const ['OK便利商店'],
        accountRecordsOverride: const [
          AccountRecord(id: 'voice-wallet', name: '一卡通', type: AccountType.storedValue, initialBalance: 0, sortOrder: 10),
        ],
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();
    speech.emit(VoiceTransactionEntryPage.exampleTranscript);
    await tester.pump();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pump();
    expect(speech.stopCalls, 1);
    expect(find.byKey(VoiceTransactionEntryPage.candidateKey), findsNothing);
    speech.emitError('stop pending');
    await tester.pump();
    expect(tester.widget<FilledButton>(
      find.byKey(VoiceTransactionEntryPage.parseKey)).onPressed, isNull);
    expect(tester.widget<FilledButton>(
      find.byKey(VoiceTransactionEntryPage.microphoneKey)).onPressed, isNull);
    expect(tester.widget<TextField>(
      find.byKey(VoiceTransactionEntryPage.transcriptFieldKey)).readOnly, isTrue);
    stopGate.complete();
    await tester.pumpAndSettle();
    expect(speech.stopCalls, 1);
    expect(find.byKey(VoiceTransactionEntryPage.candidateKey), findsOneWidget);
    expect(_transcriptText(tester), VoiceTransactionEntryPage.exampleTranscript);
  });

  testWidgets('completed stop while port is active cannot authorize parse',
      (tester) async {
    _useTallViewport(tester);
    final speech = _ControllableSpeechPort()..keepActiveOnStop = true;
    await tester.pumpWidget(MaterialApp(
      home: VoiceTransactionEntryPage(
        speechPort: speech,
        categoryOptionsOverride: const ['早餐'],
        merchantOptionsOverride: const ['OK便利商店'],
        accountRecordsOverride: const [
          AccountRecord(id: 'voice-wallet', name: '一卡通', type: AccountType.storedValue, initialBalance: 0, sortOrder: 10),
        ],
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();
    speech.emit(VoiceTransactionEntryPage.exampleTranscript);
    await tester.pump();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pumpAndSettle();
    expect(speech.stopCalls, 1);
    expect(speech.isListening, isTrue);
    expect(find.byKey(VoiceTransactionEntryPage.candidateKey), findsNothing);
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsNothing);
    expect(find.text('無法確認語音已停止；請重試停止或稍後解析。'), findsOneWidget);
    speech.emit('stale callback');
    await tester.pump();
    expect(_transcriptText(tester), VoiceTransactionEntryPage.exampleTranscript);
    speech.keepActiveOnStop = false;
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pumpAndSettle();
    expect(speech.stopCalls, 2);
    expect(speech.isListening, isFalse);
    expect(find.byKey(VoiceTransactionEntryPage.candidateKey), findsOneWidget);
  });

  testWidgets('stopped session callbacks cannot erase reviewed draft or new speech',
      (tester) async {
    _useTallViewport(tester);
    final speech = _ControllableSpeechPort();
    await tester.pumpWidget(MaterialApp(
      home: VoiceTransactionEntryPage(
        speechPort: speech,
        categoryOptionsOverride: const ['早餐'],
        merchantOptionsOverride: const ['OK便利商店'],
        accountRecordsOverride: const [
          AccountRecord(id: 'voice-wallet', name: '一卡通', type: AccountType.storedValue, initialBalance: 0, sortOrder: 10),
        ],
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();
    final stale = speech._onResult!;
    speech.emit(VoiceTransactionEntryPage.exampleTranscript);
    await tester.pump();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.categoryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('早餐').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pumpAndSettle();
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);

    stale('支付999元', true);
    await tester.pump();
    expect(_transcriptText(tester), VoiceTransactionEntryPage.exampleTranscript);
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);

    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();
    speech.emit('我在OK便利商店');
    stale('支付999元', true);
    await tester.pump();
    expect(_transcriptText(tester), '我在OK便利商店');
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsNothing);
  });

  testWidgets('review confirmation stays draft-only and handoff uses reviewed seed',
      (tester) async {
    _useTallViewport(tester);
    TransactionEntrySeed? capturedSeed;
    final fence = _FixtureVoiceFence();
    late final GoRouter router;
    router = GoRouter(
      initialLocation: '/voice-test',
      routes: [
        GoRoute(
          path: '/voice-test',
          builder: (context, state) => VoiceTransactionEntryPage(
            reviewedVoiceFence: fence,
            speechPort: _UnavailableSpeechPort(),
            categoryOptionsOverride: const ['早餐'],
            merchantOptionsOverride: const ['OK便利商店'],
            accountRecordsOverride: const [AccountRecord(id: 'voice-wallet', name: '一卡通 Money', type: AccountType.eWallet, initialBalance: 0, sortOrder: 10)],
          ),
        ),
        GoRoute(
          path: '/transaction-test',
          name: TransactionEntryPage.routeName,
          builder: (context, state) {
            capturedSeed = state.extra as TransactionEntrySeed?;
            return const Scaffold(body: Text('transaction-seed-received'));
          },
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.exampleKey));
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pumpAndSettle();

    expect(find.text('交易類型：支出'), findsOneWidget);
    expect(find.text('商家候選：OK便利商店'), findsOneWidget);
    expect(find.text('付款候選：一卡通'), findsOneWidget);
    expect(find.text('總金額：72'), findsOneWidget);

    await tester.tap(find.byKey(VoiceTransactionEntryPage.categoryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('早餐').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pumpAndSettle();

    expect(find.text('目前仍是交易草稿；尚未建立任何正式交易。'), findsOneWidget);
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);

    final reserved = Completer<bool>();
    fence.reserveGate = reserved;
    await tester.tap(find.byKey(VoiceTransactionEntryPage.handoffKey));
    await tester.pump();
    await tester.enterText(find.byKey(VoiceTransactionEntryPage.amountKey), '70');
    await tester.pump();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pump();
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(VoiceTransactionEntryPage.handoffKey))
        .onPressed, isNull); // re-confirmed, but exact earlier handoff is still pending
    reserved.complete(true);
    await tester.pumpAndSettle();
    expect(capturedSeed, isNull); // previous amount/confirmation cannot escape
    expect(find.text('transaction-seed-received'), findsNothing);
    fence.reserveGate = null;
    await tester.enterText(find.byKey(VoiceTransactionEntryPage.amountKey), '72');
    await tester.pump();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.handoffKey));
    await tester.pumpAndSettle();

    expect(find.text('transaction-seed-received'), findsOneWidget);
    expect(capturedSeed, isNotNull);
    expect(capturedSeed!.requireFinalSave, isTrue);
    expect(capturedSeed!.returnSavedRecordId, isTrue);
    expect(capturedSeed!.amount, 72);
    expect(capturedSeed!.accountName, '一卡通 Money');
    expect(capturedSeed!.reviewedPaymentAccountId, 'voice-wallet');
    expect(capturedSeed!.merchantName, 'OK便利商店');
    expect(capturedSeed!.category, '早餐');
    expect(capturedSeed!.note, contains('來源：語音／文字快速記帳'));
    expect(capturedSeed!.note, contains('大熱拿 × 1'));
    expect(capturedSeed!.note, contains('花生吐司 × 1'));
    expect(capturedSeed!.note, isNot(contains(VoiceTransactionEntryPage.exampleTranscript)));
    final stableId = capturedSeed!.stableRecordId;
    expect(stableId, startsWith('voice-'));

    // A denied/failed microphone launch is not a new parsed source.
    // Preserve the existing draft identity and reviewed fields.
    router.pop();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.microphoneKey));
    await tester.pumpAndSettle();
    expect(_transcriptText(tester), VoiceTransactionEntryPage.exampleTranscript);
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);
    await tester.tap(find.byKey(VoiceTransactionEntryPage.handoffKey));
    await tester.pumpAndSettle();
    expect(capturedSeed!.stableRecordId, stableId);
    expect(capturedSeed!.amount, 72);
    expect(capturedSeed!.reviewedPaymentAccountId, 'voice-wallet');

    // Returning from entry and editing/reconfirming the same parsed draft
    // must not allocate a new formal transaction identity.
    router.pop();
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(VoiceTransactionEntryPage.amountKey), '70');
    await tester.pumpAndSettle();
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsNothing);
    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.handoffKey));
    await tester.pumpAndSettle();
    expect(capturedSeed!.stableRecordId, stableId);
    expect(capturedSeed!.amount, 70);

    // A wrong receipt must not consume the reviewed draft.
    router.pop<String>('unrelated-id');
    await tester.pumpAndSettle();
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);
    await tester.tap(find.byKey(VoiceTransactionEntryPage.handoffKey));
    await tester.pumpAndSettle();
    expect(capturedSeed!.stableRecordId, stableId);

    // Only the matching successful Save receipt consumes this draft.
    router.pop<String>(stableId);
    await tester.pumpAndSettle();
    expect(_transcriptText(tester), isEmpty);
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsNothing);
    expect(find.text('此草稿已保存記帳；請輸入下一筆交易。'), findsOneWidget);

    // Explicitly starting a new parsed source may represent another real
    // purchase, even when the same example text is reused.
    await tester.tap(find.byKey(VoiceTransactionEntryPage.exampleKey));
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.categoryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('早餐').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(VoiceTransactionEntryPage.handoffKey));
    await tester.pumpAndSettle();
    expect(capturedSeed!.stableRecordId, startsWith('voice-'));
    expect(capturedSeed!.stableRecordId, isNot(stableId));
  });

  testWidgets('post-confirm edit invalidates stale handoff authority', (tester) async {
    _useTallViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: VoiceTransactionEntryPage(
          speechPort: _UnavailableSpeechPort(),
          categoryOptionsOverride: const ['早餐'],
          merchantOptionsOverride: const ['OK便利商店'],
          accountRecordsOverride: const [AccountRecord(id: 'voice-wallet', name: '一卡通', type: AccountType.storedValue, initialBalance: 0, sortOrder: 10)],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.exampleKey));
    await tester.tap(find.byKey(VoiceTransactionEntryPage.parseKey));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.categoryKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('早餐').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(VoiceTransactionEntryPage.confirmKey));
    await tester.pumpAndSettle();
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsOneWidget);

    await tester.enterText(
      find.byKey(VoiceTransactionEntryPage.amountKey),
      '70',
    );
    await tester.pumpAndSettle();

    expect(find.byKey(VoiceTransactionEntryPage.reconfirmKey), findsOneWidget);
    expect(find.byKey(VoiceTransactionEntryPage.handoffKey), findsNothing);
  });
}

String _transcriptText(WidgetTester tester) {
  final field = tester.widget<TextField>(
    find.byKey(VoiceTransactionEntryPage.transcriptFieldKey),
  );
  return field.controller?.text ?? '';
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

class _FixtureVoiceFence implements ReviewedVoiceSaveFence {
  Completer<bool>? reserveGate;
  @override
  Future<bool> reserve(String id, int generation) async {
    final gate = reserveGate;
    return gate == null ? true : await gate.future;
  }
  @override
  Future<ReviewedVoiceClaim?> claim(String id, int generation) async => null;
  @override
  Future<VoiceReceiptReadback> inspect() async =>
      const VoiceReceiptReadback(VoiceReceiptState.none);
  @override
  Future<bool> acknowledgeRecorded(String id) async => true;
}

class _UnavailableSpeechPort implements VoiceSpeechRecognitionPort {
  @override
  bool get isListening => false;

  @override
  Future<void> cancel() async {}

  @override
  Future<VoiceSpeechStartResult> start({
    required VoiceSpeechResultCallback onResult,
    required VoiceSpeechStatusCallback onStatus,
    required VoiceSpeechErrorCallback onError,
  }) async {
    return const VoiceSpeechStartResult(
      started: false,
      message: '語音辨識不可用或麥克風權限未授權；你仍可直接輸入文字。',
    );
  }

  @override
  Future<void> stop() async {}
}

class _ControllableSpeechPort implements VoiceSpeechRecognitionPort {
  bool _active = false;
  VoiceSpeechResultCallback? _onResult;
  VoiceSpeechErrorCallback? _onError;
  Completer<void>? stopGate;
  int stopCalls = 0;
  bool keepActiveOnStop = false;

  void emitError(String message) => _onError?.call(message);

  @override
  bool get isListening => _active;

  void emit(String words, {bool isFinal = false}) {
    _onResult?.call(words, isFinal);
  }

  @override
  Future<void> cancel() async {
    _active = false;
  }

  @override
  Future<VoiceSpeechStartResult> start({
    required VoiceSpeechResultCallback onResult,
    required VoiceSpeechStatusCallback onStatus,
    required VoiceSpeechErrorCallback onError,
  }) async {
    _onResult = onResult;
    _onError = onError;
    _active = true;
    onStatus('listening');
    return const VoiceSpeechStartResult(started: true);
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    await stopGate?.future;
    if (!keepActiveOnStop) _active = false;
  }
}

class _DeferredPlatformSpeech implements SpeechToText {
  final initializeRequested = Completer<void>();
  final initializeGate = Completer<bool>();
  final localeRequested = Completer<void>();
  final localeGate = Completer<List<LocaleName>>();
  int localeRequests = 0;
  int listenRequests = 0;
  bool nativeListening = false;
  bool failStop = false;
  bool keepNativeListeningOnStop = false;
  final listenRequested = Completer<void>();
  Completer<void>? listenGate;
  int cancelRequests = 0;
  int stopRequests = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    switch (invocation.memberName) {
      case #initialize:
        initializeRequested.complete();
        return initializeGate.future;
      case #locales:
        localeRequests++;
        localeRequested.complete();
        return localeGate.future;
      case #listen:
        listenRequests++;
        if (!listenRequested.isCompleted) listenRequested.complete();
        final gate = listenGate;
        if (gate != null) {
          return gate.future.then((_) { nativeListening = true; });
        }
        nativeListening = true;
        return Future<void>.value();
      case #cancel:
        cancelRequests++;
        nativeListening = false;
        return Future<void>.value();
      case #stop:
        stopRequests++;
        if (failStop) return Future<void>.error(StateError('stop failed'));
        if (!keepNativeListeningOnStop) nativeListening = false;
        return Future<void>.value();
      case #isListening:
        return nativeListening;
      default:
        return super.noSuchMethod(invocation);
    }
  }
}
