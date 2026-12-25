import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'issue13_lab_sep_oct_descriptor.dart';

/// Lab-only native process custody; Dart timeout is not native process exit.
class LabL1DispatchFence {
  LabL1DispatchFence(Directory directory)
      : _file = File(
          '${directory.path}${Platform.pathSeparator}l1-native-inflight.json',
        );

  final File _file;
  static const unresolved = 'L1_NATIVE_INFLIGHT_UNRESOLVED';
  static final _requestPattern = RegExp(r'^[0-9]{1,24}$');
  static final _shaPattern = RegExp(r'^[0-9a-f]{64}$');

  Future<void> requireClear() async {
    if (await FileSystemEntity.type(_file.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError(unresolved);
    }
  }

  /// Exclusive create preserves a torn marker as HOLD after any crash.
  Future<void> begin({
    required int firstPage,
    required String requestId,
    required String pdfSha256,
  }) async {
    if (firstPage < 1 ||
        firstPage > 100000 ||
        !_requestPattern.hasMatch(requestId) ||
        !_shaPattern.hasMatch(pdfSha256)) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    final record = <String, Object>{
      'version': 1,
      'first_page': firstPage,
      'request_id': requestId,
      'pdf_sha256': pdfSha256,
    };
    await _beginRecord(record);
  }

  // Same durable marker as July/August export: neither operation may
  // dispatch over an unresolved worker from the other period.
  static Map<String, Object> _ownerOpenRecord(String role, String requestId) {
    if ((role != 'sorted' && role != 'draw_order') ||
        !_requestPattern.hasMatch(requestId)) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    return <String, Object>{
      'version': 2,
      'operation': 'may_june_owner_open',
      'role': role,
      'request_id': requestId,
    };
  }

  Future<void> beginOwnerOpen({
    required String role,
    required String requestId,
  }) => _beginRecord(_ownerOpenRecord(role, requestId));

  // Only a matching renderer-closed terminal envelope can clear the marker.
  Future<void> completeOwnerOpen({
    required String role,
    required String requestId,
    required Map<String, dynamic> result,
  }) async {
    final record = _ownerOpenRecord(role, requestId);
    if (result['request_id'] != requestId ||
        result['status'] != 'complete' ||
        result['stage'] != 'L1_OWNER_RENDERER_OPEN_COMPLETE' ||
        result['role'] != role ||
        result['page_count'] != 77000 ||
        result['authority'] != 'LAB_OWNER_ATTESTED_BYTES_ONLY' ||
        result['global_not_win'] != 'HOLD') {
      throw StateError(unresolved);
    }
    await _completeRecord(record);
  }


  static const mayJuneDrawSha256 =
      'bd80ee884233f7f38ad9004622d2bb004204f2dca50de373788e022c7018dba6';

  /// Expose tokens only after the pinned V3 marker and terminal verify.
  Future<List<String>> runDrawPage({
    required int page,
    required String requestId,
    required Future<Map<String, dynamic>> Function(
        Future<void> Function() reserve) dispatch,
  }) async {
    _drawRecord(page, requestId, mayJuneDrawSha256);
    await requireClear();
    final result = await dispatch(() => beginDrawPage(
          page: page, requestId: requestId, pdfSha256: mayJuneDrawSha256,
        ));
    await completeDrawPage(
      page: page, requestId: requestId, pdfSha256: mayJuneDrawSha256,
      result: result,
    );
    return List<String>.unmodifiable((result['tokens'] as List).cast<String>());
  }

  // V3 shares the exclusive marker with both older operations.
  static Map<String, Object> _drawRecord(
      int page, String requestId, String pdfSha256) {
    if (page < 1 || page > 77000 ||
        !_requestPattern.hasMatch(requestId) ||
        !_shaPattern.hasMatch(pdfSha256)) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    return <String, Object>{
      'version': 3,
      'operation': 'may_june_draw_page',
      'role': 'draw_order',
      'page': page,
      'request_id': requestId,
      'pdf_sha256': pdfSha256,
    };
  }

  Future<void> beginDrawPage({
    required int page,
    required String requestId,
    required String pdfSha256,
  }) => _beginRecord(_drawRecord(page, requestId, pdfSha256));

  Future<void> completeDrawPage({
    required int page,
    required String requestId,
    required String pdfSha256,
    required Map<String, dynamic> result,
  }) async {
    final record = _drawRecord(page, requestId, pdfSha256);
    final tokens = result['tokens'];
    if (result['request_id'] != requestId ||
        result['status'] != 'complete' ||
        result['stage'] != 'L1_OWNER_DRAW_PAGE_COMPLETE' ||
        result['role'] != 'draw_order' ||
        result['page'] != page ||
        result['page_count'] != 77000 ||
        result['pages_read'] != 1 ||
        result['pdf_sha256'] != pdfSha256 ||
        result['authority'] != 'LAB_OWNER_ATTESTED_BYTES_ONLY' ||
        result['global_not_win'] != 'HOLD' ||
        tokens is! List ||
        tokens.length != 50 ||
        tokens.any((token) => token is! String ||
            !RegExp(r'^[A-Z]{2}[0-9]{8}$').hasMatch(token)) ||
        tokens.toSet().length != 50) {
      throw StateError(unresolved);
    }
    await _completeRecord(record);
  }

  static const mayJuneSortedSha256 =
      '1efe4dcc5af410c9b5cfaf3ca605c2b8aea1e9259a4f16ebd8f8b9ea7110d0fe';
  static final _full10 = RegExp(r'^[A-Z]{2}[0-9]{8}$');

  static Map<String, Object> _sortedSearchRecord(
      String candidate, String requestId) {
    if (candidate.length != 10 || !_full10.hasMatch(candidate) ||
        !_requestPattern.hasMatch(requestId)) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    return <String, Object>{
      'version': 4,
      'operation': 'may_june_sorted_search',
      'role': 'sorted',
      'candidate': candidate,
      'request_id': requestId,
      'pdf_sha256': mayJuneSortedSha256,
    };
  }

  Future<void> beginSortedSearch({
    required String candidate,
    required String requestId,
  }) async => _beginRecord(_sortedSearchRecord(candidate, requestId));

  /// A bounded, non-link receipt read shared by live sorted polling and recovery.
  Future<Map<String, dynamic>> readSortedReceipt(String requestId) async {
    if (!_requestPattern.hasMatch(requestId)) throw StateError(unresolved);
    final terminal = File(
      '${_file.parent.path}${Platform.pathSeparator}platform_probe_$requestId.json',
    );
    return _readBoundedObject(terminal, 4096);
  }

  /// No result reaches the UI until the exclusive reservation and terminal
  /// identity are verified. A failed dispatch retains its marker.
  Future<Map<String, dynamic>> runSortedSearch({
    required String candidate,
    required String requestId,
    required Future<Map<String, dynamic>> Function(
        Future<void> Function() reserve) dispatch,
  }) async {
    _sortedSearchRecord(candidate, requestId);
    await requireClear();
    var reserved = false;
    final result = await dispatch(() async {
      if (reserved) throw StateError(unresolved);
      await beginSortedSearch(candidate: candidate, requestId: requestId);
      reserved = true;
    });
    if (!reserved) throw StateError(unresolved);
    await completeSortedSearch(
      candidate: candidate, requestId: requestId, result: result,
    );
    return Map<String, dynamic>.unmodifiable({
      ...result,
      'tokens': List<String>.unmodifiable((result['tokens'] as List).cast<String>()),
    });
  }

  /// A sampled miss only releases the worker fence; it never proves NOT_WIN.
  Future<void> completeSortedSearch({
    required String candidate,
    required String requestId,
    required Map<String, dynamic> result,
  }) async {
    final record = _sortedSearchRecord(candidate, requestId);
    final reads = result['pages_read'];
    final matched = result['matched'];
    final page = result['matched_page'];
    final tokens = result['tokens'];
    if (result['request_id'] != requestId ||
        result['status'] != 'complete' ||
        result['stage'] != 'L1_OWNER_SORTED_SEARCH_COMPLETE' ||
        result['role'] != 'sorted' ||
        result['candidate'] != candidate ||
        result['page_count'] is! int || result['page_count'] != 77000 ||
        reads is! int || reads < 1 || reads > 17 ||
        result['pdf_sha256'] != mayJuneSortedSha256 ||
        result['authority'] != 'LAB_OWNER_ATTESTED_BYTES_ONLY' ||
        result['global_not_win'] != 'HOLD' ||
        matched is! bool || tokens is! List ||
        !result.containsKey('matched_page') ||
        !result.containsKey('returned_token')) {
      throw StateError(unresolved);
    }
    if (matched) {
      if (page is! int || page < 1 || page > 77000 ||
          result['returned_token'] != candidate ||
          tokens.length != 50 ||
          tokens.any((token) => token is! String ||
              token.length != 10 || !_full10.hasMatch(token)) ||
          !tokens.contains(candidate)) {
        throw StateError(unresolved);
      }
      final ordered = tokens.cast<String>();
      for (var i = 1; i < ordered.length; i++) {
        if (ordered[i - 1].compareTo(ordered[i]) >= 0) {
          throw StateError(unresolved);
        }
      }
    } else if (page != null || result['returned_token'] != null ||
        tokens.isNotEmpty) {
      throw StateError(unresolved);
    }
    await _completeRecord(record);
  }

  // V5 reserves the same exclusive marker before any dual-role dispatch.
  static Map<String, Object> _dualPositiveRecord(
      String candidate, int drawPage, String requestId) {
    if (candidate.length != 10 || !_full10.hasMatch(candidate) ||
        drawPage < 1 || drawPage > 77000 ||
        !_requestPattern.hasMatch(requestId)) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    return <String, Object>{
      'version': 5,
      'operation': 'may_june_dual_positive',
      'candidate': candidate,
      'draw_page': drawPage,
      'request_id': requestId,
      'draw_sha256': mayJuneDrawSha256,
      'sorted_sha256': mayJuneSortedSha256,
    };
  }

  Future<void> beginDualPositive({
    required String candidate,
    required int drawPage,
    required String requestId,
  }) async {
    final record = _dualPositiveRecord(candidate, drawPage, requestId);
    final terminal = _dualTerminal(requestId);
    if (await FileSystemEntity.type(terminal.path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError(unresolved);
    }
    await _beginRecord(record);
  }

  // V6 is not activated by any UI or MethodChannel yet. It reuses the
  // existing exclusive global marker and retained result path.
  static Map<String, Object> _sepOctRecord(
      String candidate, int drawPage, String requestId) {
    if (candidate.length != 10 || !_full10.hasMatch(candidate) ||
        drawPage < 1 || drawPage > LabSepOctSource.pages ||
        !_requestPattern.hasMatch(requestId)) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    return <String, Object>{
      'version': 6,
      'operation': 'sep_oct_dual_positive',
      'period': LabSepOctSource.period,
      'tier': LabSepOctSource.tier,
      'descriptor_version': LabSepOctSource.descriptorVersion,
      'parser_version': 'pdf-renderer-l1-v1',
      'candidate': candidate,
      'draw_page': drawPage,
      'request_id': requestId,
      'draw_role': 'DRAW_ORDER',
      'draw_bytes': LabSepOctSource.draw.bytes,
      'draw_sha256': LabSepOctSource.draw.sha256,
      'sorted_role': 'SORTED',
      'sorted_bytes': LabSepOctSource.sorted.bytes,
      'sorted_sha256': LabSepOctSource.sorted.sha256,
      'page_count': LabSepOctSource.pages,
    };
  }

  Future<void> beginSepOctPositive({
    required String candidate, required int drawPage, required String requestId,
  }) async {
    final record = _sepOctRecord(candidate, drawPage, requestId);
    if (await FileSystemEntity.type(_dualTerminal(requestId).path,
        followLinks: false) != FileSystemEntityType.notFound) {
      throw StateError(unresolved);
    }
    await _beginRecord(record);
  }

  Future<void> requireSepOctReservation({
    required String candidate, required int drawPage, required String requestId,
  }) => _verifyRecord(_sepOctRecord(candidate, drawPage, requestId));

  static Map<String, Object> _sepOctGapRecord(String candidate, String requestId) {
    if (candidate.length != 10 || !_full10.hasMatch(candidate) ||
        !_requestPattern.hasMatch(requestId)) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    return <String, Object>{
      'version': 7, 'operation': 'sep_oct_sorted_gap',
      'period': LabSepOctSource.period, 'tier': LabSepOctSource.tier,
      'descriptor_version': LabSepOctSource.descriptorVersion,
      'parser_version': 'pdf-renderer-l1-v1',
      'candidate': candidate, 'request_id': requestId,
      'sorted_role': 'SORTED', 'sorted_bytes': LabSepOctSource.sorted.bytes,
      'sorted_sha256': LabSepOctSource.sorted.sha256,
      'page_count': LabSepOctSource.pages,
    };
  }

  Future<void> beginSepOctGap({required String candidate, required String requestId}) async {
    final record = _sepOctGapRecord(candidate, requestId);
    if (await FileSystemEntity.type(_dualTerminal(requestId).path,
        followLinks: false) != FileSystemEntityType.notFound) {
      throw StateError(unresolved);
    }
    await _beginRecord(record);
  }

  Future<LabSepOctGapResult> dispatchSepOctGap({
    required String candidate, required String requestId, required File sortedSource,
    MethodChannel channel = const MethodChannel('pdf_text'),
    Duration timeout = const Duration(minutes: 10),
    Duration pollInterval = const Duration(milliseconds: 500),
  }) async {
    final record = _sepOctGapRecord(candidate, requestId);
    if (timeout <= Duration.zero || timeout > const Duration(minutes: 10) ||
        pollInterval <= Duration.zero) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    final path = sortedSource.absolute.path;
    if (await FileSystemEntity.type(path, followLinks: false) != FileSystemEntityType.file) {
      throw StateError(unresolved);
    }
    final terminal = _dualTerminal(requestId);
    await beginSepOctGap(candidate: candidate, requestId: requestId);
    await _verifyRecord(record);
    final clock = Stopwatch()..start();
    final accepted = await channel.invokeMethod<bool>(
      'startPlatformPdfProbe', <String, Object?>{
        'path': path, 'resultPath': terminal.path, 'requestId': requestId,
        'candidate': 'LAB_SEP_OCT_SORTED_GAP:$candidate',
      },
    ).timeout(timeout, onTimeout: () => throw StateError(unresolved));
    if (accepted != true) throw StateError(unresolved);
    while (clock.elapsed < timeout) {
      await _verifyRecord(record);
      if (await FileSystemEntity.type(terminal.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        final polled = await _readBoundedObject(terminal, 4096);
        if (clock.elapsed >= timeout || polled['request_id'] != requestId) {
          throw StateError(unresolved);
        }
        if (polled['status'] == 'complete') {
          return completeSepOctGap(candidate: candidate, requestId: requestId);
        }
        if (polled['status'] != 'running') throw StateError(unresolved);
      }
      final remaining = timeout - clock.elapsed;
      if (remaining <= Duration.zero) break;
      await Future<void>.delayed(remaining < pollInterval ? remaining : pollInterval);
    }
    throw StateError(unresolved);
  }

  Future<LabSepOctGapResult> completeSepOctGap({
    required String candidate, required String requestId,
  }) async {
    final record = _sepOctGapRecord(candidate, requestId);
    await _verifyRecord(record);
    final result = await _readCanonicalObject(_dualTerminal(requestId), 4096);
    final page = result['sorted_page'];
    final reads = result['sorted_pages_read'];
    final lower = result['lower_token'];
    final upper = result['upper_token'];
    final tokens = result['sorted_tokens'];
    if (page is! int || page < 1 || page > LabSepOctSource.pages ||
        reads is! int || reads < 1 || reads > 17 ||
        lower is! String || upper is! String || tokens is! List ||
        tokens.length != 50 || tokens.toSet().length != 50 ||
        tokens.any((t) => t is! String || t.length != 10 || !_full10.hasMatch(t)) ||
        tokens.contains(candidate) || lower.compareTo(candidate) >= 0 ||
        candidate.compareTo(upper) >= 0) {
      throw StateError(unresolved);
    }
    final values = tokens.cast<String>();
    for (var i = 1; i < values.length; i++) {
      if (values[i - 1].compareTo(values[i]) >= 0) throw StateError(unresolved);
    }
    final upperIndex = values.indexOf(upper);
    if (upperIndex <= 0 || values[upperIndex - 1] != lower) throw StateError(unresolved);
    final expected = <String, Object>{
      ...record,
      'status': 'complete', 'stage': 'L1_SEP_OCT_SORTED_GAP_COMPLETE',
      'authority': 'LAB_BOUNDED_INTERIOR_GAP_ONLY', 'global_not_win': 'HOLD',
      'renderer_closed': true, 'lease_released': true,
      'sorted_page': page, 'sorted_pages_read': reads,
      'lower_token': lower, 'upper_token': upper, 'sorted_tokens': values,
    };
    if (jsonEncode(result) != jsonEncode(expected)) throw StateError(unresolved);
    await _completeRecord(record);
    return LabSepOctGapResult._(candidate, page, reads, lower, upper);
  }

  /// Dispatch exactly once through the new V6 worker command. The native
  /// worker independently verifies both role-pinned source bytes at point of use.
  Future<LabSepOctPositiveResult> dispatchSepOctPositive({
    required String candidate,
    required int drawPage,
    required String requestId,
    required File drawSource,
    required File sortedSource,
    MethodChannel channel = const MethodChannel('pdf_text'),
    Duration timeout = const Duration(minutes: 10),
    Duration pollInterval = const Duration(milliseconds: 500),
  }) async {
    _sepOctRecord(candidate, drawPage, requestId);
    if (timeout <= Duration.zero || timeout > const Duration(minutes: 10) ||
        pollInterval <= Duration.zero) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    final drawPath = drawSource.absolute.path;
    final sortedPath = sortedSource.absolute.path;
    if (await FileSystemEntity.type(drawPath, followLinks: false) !=
            FileSystemEntityType.file ||
        await FileSystemEntity.type(sortedPath, followLinks: false) !=
            FileSystemEntityType.file ||
        await FileSystemEntity.identical(drawPath, sortedPath)) {
      throw StateError(unresolved);
    }
    final terminal = _dualTerminal(requestId);
    await beginSepOctPositive(
      candidate: candidate, drawPage: drawPage, requestId: requestId,
    );
    await requireSepOctReservation(
      candidate: candidate, drawPage: drawPage, requestId: requestId,
    );
    final clock = Stopwatch()..start();
    final accepted = await channel.invokeMethod<bool>(
      'startPlatformPdfProbe',
      <String, Object?>{
        'path': drawPath,
        'sorted_pdf_path': sortedPath,
        'resultPath': terminal.path,
        'requestId': requestId,
        'candidate': 'LAB_SEP_OCT_DUAL_POSITIVE:$candidate:$drawPage',
      },
    ).timeout(timeout, onTimeout: () => throw StateError(unresolved));
    if (accepted != true) throw StateError(unresolved);
    while (clock.elapsed < timeout) {
      await requireSepOctReservation(
        candidate: candidate, drawPage: drawPage, requestId: requestId,
      );
      if (await FileSystemEntity.type(terminal.path, followLinks: false) !=
          FileSystemEntityType.notFound) {
        // Running heartbeat uses legacy worker metadata, NOT a V6 receipt.
        // Parse it only to continue waiting; exact canonical terminal is
        // independently reread and verified before clearing the reservation.
        final polled = await _readBoundedObject(terminal, 4096);
        if (clock.elapsed >= timeout || polled['request_id'] != requestId) {
          throw StateError(unresolved);
        }
        if (polled['status'] == 'complete') {
          return completeSepOctPositive(
            candidate: candidate, drawPage: drawPage, requestId: requestId,
          );
        }
        if (polled['status'] != 'running') throw StateError(unresolved);
      }
      final remaining = timeout - clock.elapsed;
      if (remaining <= Duration.zero) break;
      await Future<void>.delayed(
        remaining < pollInterval ? remaining : pollInterval,
      );
    }
    throw StateError(unresolved);
  }

  // V6 complete only after an exact canonical receipt from the retained path.
  // No optional fields, running/miss/failure, stale protocol, or guessed zeros.
  Future<LabSepOctPositiveResult> completeSepOctPositive({
    required String candidate, required int drawPage, required String requestId,
  }) async {
    final record = _sepOctRecord(candidate, drawPage, requestId);
    await _verifyRecord(record);
    final result = await _readCanonicalObject(_dualTerminal(requestId), 4096);
    final sortedPage = result['sorted_page'];
    final reads = result['sorted_pages_read'];
    bool validTokens(dynamic tokens, bool sorted) {
      if (tokens is! List || tokens.length != 50 ||
          tokens.any((t) => t is! String || t.length != 10 ||
              !_full10.hasMatch(t)) ||
          tokens.toSet().length != 50 || !tokens.contains(candidate)) {
        return false;
      }
      final values = tokens.cast<String>();
      for (var i = 1; sorted && i < values.length; i++) {
        if (values[i - 1].compareTo(values[i]) >= 0) return false;
      }
      return true;
    }
    if (record.entries.any((e) => result[e.key].runtimeType != e.value.runtimeType ||
        result[e.key] != e.value) ||
        sortedPage is! int || sortedPage < 1 ||
        sortedPage > LabSepOctSource.pages ||
        reads is! int || reads < 1 || reads > 17 ||
        result['draw_pages_read'] is! int || result['draw_pages_read'] != 1 ||
        result['draw_extraction_complete'] != true ||
        result['sorted_extraction_complete'] != true ||
        result['renderer_closed'] != true || result['lease_released'] != true ||
        !validTokens(result['draw_tokens'], false) ||
        !validTokens(result['sorted_tokens'], true)) {
      throw StateError(unresolved);
    }
    final expected = <String, Object>{
      ...record,
      'status': 'complete',
      'stage': 'L1_SEP_OCT_DUAL_POSITIVE_COMPLETE',
      'authority': 'LAB_DIAGNOSTIC_ONLY',
      'global_not_win': 'HOLD',
      'renderer_closed': true,
      'lease_released': true,
      'draw_pages_read': 1,
      'sorted_page': sortedPage,
      'sorted_pages_read': reads,
      'draw_extraction_complete': true,
      'sorted_extraction_complete': true,
      'draw_tokens': result['draw_tokens'] as List,
      'sorted_tokens': result['sorted_tokens'] as List,
    };
    // Canonical order and values must agree with the native V6 encoder.
    if (jsonEncode(result) != jsonEncode(expected)) throw StateError(unresolved);
    await _completeRecord(record);
    return LabSepOctPositiveResult._(candidate, drawPage, sortedPage, reads);
  }

  Future<Map<String, dynamic>> _readCanonicalObject(File file, int limit) async {
    // Read once; a second read of a different file could falsely validate.
    try {
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw StateError(unresolved);
      }
      final handle = await file.open();
      try {
        final size = await handle.length();
        if (size <= 0 || size > limit) throw StateError(unresolved);
        final bytes = await handle.read(limit + 1);
        if (bytes.length != size || bytes.length > limit) throw StateError(unresolved);
        final raw = utf8.decode(bytes);
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic> ||
            raw != '${jsonEncode(decoded)}\n') {
          throw StateError(unresolved);
        }
        return decoded;
      } finally {
        await handle.close();
      }
    } catch (_) {
      throw StateError(unresolved);
    }
  }

  File _dualTerminal(String requestId) => File(
      '${_file.parent.path}${Platform.pathSeparator}platform_probe_$requestId.json');

  /// Reserve before calling the worker. The caller cannot skip or repeat
  /// reservation through a callback. Only the retained, validated terminal
  /// receipt can release the marker; exceptions and timeouts leave HOLD.
  Future<void> runDualPositive({
    required String candidate,
    required int drawPage,
    required String requestId,
    required Future<void> Function() dispatch,
  }) async {
    await beginDualPositive(
      candidate: candidate, drawPage: drawPage, requestId: requestId,
    );
    await dispatch();
    await completeDualPositive(
      candidate: candidate, drawPage: drawPage, requestId: requestId,
    );
  }

  /// Dedicated V5 channel adapter. No legacy result deletion or fallback.
  /// The native service independently verifies role-pinned source bytes.
  Future<void> dispatchDualPositive({
    required String candidate,
    required int drawPage,
    required String requestId,
    required File drawSource,
    required File sortedSource,
    MethodChannel channel = const MethodChannel('pdf_text'),
    Duration timeout = const Duration(minutes: 10),
    Duration pollInterval = const Duration(milliseconds: 500),
  }) async {
    _dualPositiveRecord(candidate, drawPage, requestId);
    if (timeout <= Duration.zero || timeout > const Duration(minutes: 10) ||
        pollInterval <= Duration.zero) {
      throw ArgumentError('L1_NATIVE_DISPATCH_ID_INVALID');
    }
    final drawPath = drawSource.absolute.path;
    final sortedPath = sortedSource.absolute.path;
    if (await FileSystemEntity.type(drawPath, followLinks: false) !=
            FileSystemEntityType.file ||
        await FileSystemEntity.type(sortedPath, followLinks: false) !=
            FileSystemEntityType.file ||
        await FileSystemEntity.identical(drawPath, sortedPath)) {
      throw StateError(unresolved);
    }
    final terminal = _dualTerminal(requestId);
    await runDualPositive(
      candidate: candidate,
      drawPage: drawPage,
      requestId: requestId,
      dispatch: () async {
        await requireDualReservation(
          candidate: candidate, drawPage: drawPage, requestId: requestId,
        );
        final clock = Stopwatch()..start();
        final accepted = await channel.invokeMethod<bool>(
          'startPlatformPdfProbe',
          <String, Object?>{
            'path': drawPath,
            'sorted_pdf_path': sortedPath,
            'resultPath': terminal.path,
            'requestId': requestId,
            'candidate': 'LAB_MAY_JUNE_DUAL_POSITIVE:$candidate:$drawPage',
          },
        ).timeout(timeout, onTimeout: () => throw StateError(unresolved));
        if (accepted != true) {
          throw StateError(unresolved);
        }
        while (clock.elapsed < timeout) {
          await requireDualReservation(
            candidate: candidate, drawPage: drawPage, requestId: requestId,
          );
          final type = await FileSystemEntity.type(
            terminal.path, followLinks: false,
          );
          if (type != FileSystemEntityType.notFound) {
            final result = await readDualReceipt(
              candidate: candidate, drawPage: drawPage, requestId: requestId,
            );
            if (clock.elapsed >= timeout ||
                result['request_id'] != requestId) {
              throw StateError(unresolved);
            }
            if (result['status'] == 'complete') {
              return; // runDualPositive revalidates the retained receipt.
            }
            if (result['status'] != 'running') {
              throw StateError(unresolved);
            }
          }
          final remaining = timeout - clock.elapsed;
          if (remaining <= Duration.zero) {
            break;
          }
          await Future<void>.delayed(
            remaining < pollInterval ? remaining : pollInterval,
          );
        }
        throw StateError(unresolved);
      },
    );
  }

  /// Check the exact durable V5 reservation before dispatch or polling.
  Future<void> requireDualReservation({
    required String candidate,
    required int drawPage,
    required String requestId,
  }) => _verifyRecord(_dualPositiveRecord(candidate, drawPage, requestId));

  /// Read only the bounded retained receipt for the active V5 reservation.
  /// A running receipt is not authority to release the marker.
  Future<Map<String, dynamic>> readDualReceipt({
    required String candidate,
    required int drawPage,
    required String requestId,
  }) async {
    await requireDualReservation(
      candidate: candidate, drawPage: drawPage, requestId: requestId,
    );
    return _readBoundedObject(_dualTerminal(requestId), 4096);
  }

  // Only full positive evidence can release V5; misses and failures stay HOLD.
  Future<void> completeDualPositive({
    required String candidate,
    required int drawPage,
    required String requestId,
  }) async {
    final record = _dualPositiveRecord(candidate, drawPage, requestId);
    final result = await readDualReceipt(
      candidate: candidate, drawPage: drawPage, requestId: requestId,
    );
    final sortedPage = result['sorted_page'];
    final reads = result['sorted_pages_read'];
    bool validTokens(dynamic tokens, bool sorted) {
      if (tokens is! List || tokens.length != 50 ||
          tokens.any((t) => t is! String || t.length != 10 ||
              !_full10.hasMatch(t)) ||
          tokens.toSet().length != 50 || !tokens.contains(candidate)) {
        return false;
      }
      final values = tokens.cast<String>();
      for (var i = 1; sorted && i < values.length; i++) {
        if (values[i - 1].compareTo(values[i]) >= 0) return false;
      }
      return true;
    }
    if (result['request_id'] != requestId ||
        result['candidate'] != candidate ||
        result['draw_page'] is! int || result['draw_page'] != drawPage ||
        result['draw_sha256'] != mayJuneDrawSha256 ||
        result['sorted_sha256'] != mayJuneSortedSha256 ||
        result['status'] != 'complete' ||
        result['stage'] != 'L1_OWNER_DUAL_POSITIVE_COMPLETE' ||
        result['authority'] != 'LAB_DIAGNOSTIC_ONLY' ||
        result['global_not_win'] != 'HOLD' ||
        result['page_count'] is! int || result['page_count'] != 77000 ||
        result['draw_pages_read'] is! int || result['draw_pages_read'] != 1 ||
        sortedPage is! int || sortedPage < 1 || sortedPage > 77000 ||
        reads is! int || reads < 1 || reads > 17 ||
        result['draw_extraction_complete'] != true ||
        result['sorted_extraction_complete'] != true ||
        !validTokens(result['draw_tokens'], false) ||
        !validTokens(result['sorted_tokens'], true)) {
      throw StateError(unresolved);
    }
    await _completeRecord(record);
  }

  /// Reconcile an owner-open, draw-page or sorted-search marker with its retained, closed-renderer
  /// terminal result. No timeout, age or missing process implies success.
  /// Called at startup before any UI dispatch is enabled.
  Future<bool> recoverOwnerOpen() async {
    final type = await FileSystemEntity.type(_file.path, followLinks: false);
    if (type == FileSystemEntityType.notFound) return false;
    final marker = await _readBoundedObject(_file, 1024, legacyMarker: true);
    if (marker['version'] == 7) {
      final candidate = marker['candidate'];
      final requestId = marker['request_id'];
      if (candidate is! String || candidate.length != 10 || !_full10.hasMatch(candidate) ||
          requestId is! String || !_requestPattern.hasMatch(requestId)) {
        throw StateError(unresolved);
      }
      await completeSepOctGap(candidate: candidate, requestId: requestId);
      return true;
    }
    if (marker['version'] == 6) {
      final candidate = marker['candidate'];
      final drawPage = marker['draw_page'];
      final requestId = marker['request_id'];
      if (candidate is! String || candidate.length != 10 ||
          !_full10.hasMatch(candidate) || drawPage is! int ||
          drawPage < 1 || drawPage > LabSepOctSource.pages ||
          requestId is! String || !_requestPattern.hasMatch(requestId)) {
        throw StateError(unresolved);
      }
      await completeSepOctPositive(
        candidate: candidate, drawPage: drawPage, requestId: requestId,
      );
      return true;
    }

    // The existing v1 export marker requires its own JSONL/cursor evidence.
    if (marker['version'] == 1) return false;
    if (marker['version'] == 5) {
      final candidate = marker['candidate'];
      final page = marker['draw_page'];
      final requestId = marker['request_id'];
      if (candidate is! String || candidate.length != 10 ||
          !_full10.hasMatch(candidate) || page is! int ||
          page < 1 || page > 77000 || requestId is! String ||
          !_requestPattern.hasMatch(requestId)) {
        throw StateError(unresolved);
      }
      await completeDualPositive(
        candidate: candidate, drawPage: page, requestId: requestId,
      );
      return true;
    }
    if (marker['version'] == 4) {
      final candidate = marker['candidate'];
      final requestId = marker['request_id'];
      if (candidate is! String || candidate.length != 10 ||
          !_full10.hasMatch(candidate) ||
          requestId is! String || !_requestPattern.hasMatch(requestId)) {
        throw StateError(unresolved);
      }
      await _verifyRecord(_sortedSearchRecord(candidate, requestId));
      final terminal = File(
        '${_file.parent.path}${Platform.pathSeparator}platform_probe_$requestId.json',
      );
      final result = await _readBoundedObject(terminal, 4096);
      await completeSortedSearch(
        candidate: candidate, requestId: requestId, result: result,
      );
      return true;
    }
    if (marker['version'] == 3) {
      final page = marker['page'];
      final requestId = marker['request_id'];
      final sha = marker['pdf_sha256'];
      if (page is! int || page < 1 || page > 77000 ||
          requestId is! String || !_requestPattern.hasMatch(requestId) ||
          sha is! String || !_shaPattern.hasMatch(sha)) {
        throw StateError(unresolved);
      }
      await _verifyRecord(_drawRecord(page, requestId, sha));
      final terminal = File(
        '${_file.parent.path}${Platform.pathSeparator}platform_probe_$requestId.json',
      );
      final result = await _readBoundedObject(terminal, 4096);
      await completeDrawPage(
        page: page, requestId: requestId, pdfSha256: sha, result: result,
      );
      return true;
    }
    final role = marker['role'];
    final requestId = marker['request_id'];
    if (marker['version'] != 2 ||
        marker['operation'] != 'may_june_owner_open' ||
        role is! String ||
        requestId is! String ||
        (role != 'sorted' && role != 'draw_order') ||
        !_requestPattern.hasMatch(requestId)) {
      throw StateError(unresolved);
    }
    final record = _ownerOpenRecord(role, requestId);
    await _verifyRecord(record);
    final terminal = File(
      '${_file.parent.path}${Platform.pathSeparator}platform_probe_$requestId.json',
    );
    final result = await _readBoundedObject(terminal, 4096);
    await completeOwnerOpen(role: role, requestId: requestId, result: result);
    return true;
  }

  // Bound reads even if an unexpectedly large file replaces a prior result.
  // Refuse links and non-object JSON; never delete either file on read error.
  Future<Map<String, dynamic>> _readBoundedObject(File file, int limit, {
    bool legacyMarker = false,
  }) async {
    try {
      if (await FileSystemEntity.type(file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw StateError(unresolved);
      }
      final handle = await file.open();
      try {
        final size = await handle.length();
        if (size <= 0 || size > limit) throw StateError(unresolved);
        final bytes = await handle.read(limit + 1);
        if (bytes.length != size || bytes.length > limit) {
          throw StateError(unresolved);
        }
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is! Map<String, dynamic>) throw StateError(unresolved);
        if (legacyMarker && decoded['version'] != 6 && bytes.length > 512) {
          throw StateError(unresolved);
        }
        return decoded;
      } finally {
        await handle.close();
      }
    } catch (_) {
      throw StateError(unresolved);
    }
  }

  Future<void> _beginRecord(Map<String, Object> record) async {
    await requireClear();
    RandomAccessFile? handle;
    try {
      // FileMode has no exclusive-open variant. Reserve the marker path
      // atomically before writing; never overwrite a stale/torn marker.
      await _file.create(exclusive: true);
      if (await FileSystemEntity.type(_file.path, followLinks: false) !=
          FileSystemEntityType.file) {
        throw StateError(unresolved);
      }
      // Append-only avoids truncation if a competing actor changes the path.
      // Any unexpected content is rejected by the strict readback below.
      handle = await _file.open(mode: FileMode.writeOnlyAppend);
      await handle.writeString('${jsonEncode(record)}\n');
      await handle.flush();
    } on FileSystemException {
      throw StateError(unresolved);
    } finally {
      await handle?.close();
    }
    await _verifyRecord(record);
  }

  /// Call only after terminal native success and strict JSONL verification.
  Future<void> complete({
    required int firstPage,
    required String requestId,
    required String pdfSha256,
  }) async {
    await _completeRecord(<String, Object>{
      'version': 1,
      'first_page': firstPage,
      'request_id': requestId,
      'pdf_sha256': pdfSha256,
    });
  }

  Future<void> _completeRecord(Map<String, Object> record) async {
    await _verifyRecord(record);
    try {
      await _file.delete();
    } on FileSystemException {
      throw StateError(unresolved);
    }
  }

  Future<void> _verifyRecord(Map<String, Object> record) async {
    try {
      if (record['version'] == 6 || record['version'] == 7) {
        final decoded = await _readCanonicalObject(_file, 1024);
        if (jsonEncode(decoded) != jsonEncode(record)) throw StateError(unresolved);
        return;
      }
      final decoded = await _readBoundedObject(_file, 512);
      if (decoded.length != record.length ||
          record.entries.any((entry) => decoded[entry.key] != entry.value)) {
        throw StateError(unresolved);
      }
    } catch (_) {
      throw StateError(unresolved);
    }
  }
}


/// Bounded sorted interior gap only; never an award verdict.
class LabSepOctGapResult {
  const LabSepOctGapResult._(this.candidate, this.page, this.reads, this.lower, this.upper);
  final String candidate;
  final int page;
  final int reads;
  final String lower;
  final String upper;
}

/// Only returned after exact retained V6 terminal and marker clear.
class LabSepOctPositiveResult {
  const LabSepOctPositiveResult._(
    this.candidate, this.drawPage, this.sortedPage, this.sortedPagesRead,
  );
  final String candidate;
  final int drawPage;
  final int sortedPage;
  final int sortedPagesRead;
}

/// In-memory UI session custody for already fence-validated receipts.
/// Created only after both pinned roles have opened successfully. This is
/// not independent native session attestation or a formal award oracle.
class LabL1MayJuneEvidenceSession {
  int? _drawPage;
  String? _drawRequest;
  List<String> _drawTokens = const <String>[];

  void clearDraw() {
    _drawPage = null;
    _drawRequest = null;
    _drawTokens = const <String>[];
  }

  void recordDraw({
    required int page,
    required String requestId,
    required List<String> tokens,
  }) {
    clearDraw();
    if (page < 1 || page > 77000 ||
        !RegExp(r'^[0-9]{1,24}$').hasMatch(requestId) ||
        tokens.length != 50 || tokens.toSet().length != 50 ||
        tokens.any((token) => token.length != 10 ||
            !RegExp(r'^[A-Z]{2}[0-9]{8}$').hasMatch(token))) {
      throw StateError(LabL1DispatchFence.unresolved);
    }
    _drawPage = page;
    _drawRequest = requestId;
    _drawTokens = List<String>.unmodifiable(tokens);
  }

  /// Caller must use runSortedSearch's validated result, not a raw receipt.
  /// A miss or missing draw evidence never becomes a global negative.
  LabL1MayJuneConcordance? correlateSorted({
    required String candidate,
    required String requestId,
    required Map<String, dynamic> result,
  }) {
    final drawPage = _drawPage;
    final drawRequest = _drawRequest;
    final sortedPage = result['matched_page'];
    final tokens = result['tokens'];
    if (drawPage == null || drawRequest == null || requestId == drawRequest ||
        !RegExp(r'^[0-9]{1,24}$').hasMatch(requestId) ||
        !_drawTokens.contains(candidate) ||
        result['request_id'] != requestId ||
        result['candidate'] != candidate || result['returned_token'] != candidate ||
        result['role'] != 'sorted' || result['status'] != 'complete' ||
        result['stage'] != 'L1_OWNER_SORTED_SEARCH_COMPLETE' ||
        result['pdf_sha256'] != LabL1DispatchFence.mayJuneSortedSha256 ||
        result['authority'] != 'LAB_OWNER_ATTESTED_BYTES_ONLY' ||
        result['global_not_win'] != 'HOLD' || result['matched'] != true ||
        sortedPage is! int || sortedPage < 1 || sortedPage > 77000 ||
        tokens is! List || tokens.length != 50 || !tokens.contains(candidate)) {
      return null;
    }
    return LabL1MayJuneConcordance._(
      candidate, drawPage, sortedPage, drawRequest, requestId,
    );
  }
}

class LabL1MayJuneConcordance {
  const LabL1MayJuneConcordance._(
    this.candidate, this.drawPage, this.sortedPage,
    this.drawRequestId, this.sortedRequestId,
  );
  final String candidate;
  final int drawPage;
  final int sortedPage;
  final String drawRequestId;
  final String sortedRequestId;
}
