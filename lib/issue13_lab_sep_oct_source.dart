import 'dart:io';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'issue13_lab_l1_dispatch_fence.dart';

import 'issue13_lab_sep_oct_descriptor.dart';
export 'issue13_lab_sep_oct_descriptor.dart';

class LabSepOctPairCustody {
  const LabSepOctPairCustody._();
  static const authority = 'LAB_SEP_OCT_SOURCE_BYTES_ONLY';
  static const renderer = 'NOT_RUN';
  static const globalNotWin = 'HOLD';

  static Future<void> _requireRegular(File file) async {
    if (await FileSystemEntity.type(file.path, followLinks: false) !=
        FileSystemEntityType.file) {
      throw StateError('L1_SEP_OCT_SOURCE_NOT_REGULAR');
    }
  }

  static Future<void> _verify(File file, LabSepOctSource source) async {
    await _requireRegular(file);
    if (await file.length() != source.bytes) {
      throw StateError('L1_SEP_OCT_SOURCE_BYTES_MISMATCH');
    }
    final sink = Sha256().newHashSink();
    final prefix = <int>[];
    var tail = <int>[];
    var total = 0;
    await for (final chunk in file.openRead()) {
      total += chunk.length;
      if (total > source.bytes) {
        throw StateError('L1_SEP_OCT_SOURCE_BYTES_MISMATCH');
      }
      if (prefix.length < 5) prefix.addAll(chunk.take(5 - prefix.length));
      if (chunk.length >= 2048) {
        tail = chunk.sublist(chunk.length - 2048);
      } else {
        tail = <int>[...tail, ...chunk];
        tail = tail.sublist(max(0, tail.length - 2048));
      }
      sink.add(chunk);
    }
    sink.close();
    final digest = (await sink.hash()).bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    await _requireRegular(file);
    if (total != source.bytes || await file.length() != source.bytes ||
        digest != source.sha256) {
      throw StateError('L1_SEP_OCT_SOURCE_BYTES_OR_SHA_MISMATCH');
    }
    if (String.fromCharCodes(prefix) != '%PDF-' ||
        !String.fromCharCodes(tail).contains('%%EOF')) {
      throw StateError('L1_SEP_OCT_SOURCE_CONTAINER_MISMATCH');
    }
  }

  /// Sorted-only diagnostic intake; does not read or require the draw PDF.
  static Future<void> verifySortedOnly({
    required Directory labDirectory, required File sorted,
  }) async {
    final fence = LabL1DispatchFence(labDirectory);
    await fence.requireClear();
    await _verify(sorted, LabSepOctSource.sorted);
    await fence.requireClear();
  }

  /// A transient receipt of checked source bytes; never a native dispatch token.
  /// Uses the existing single global pending marker without creating or clearing it.
  static Future<LabSepOctPairCustody> verify({
    required Directory labDirectory,
    required File sorted,
    required File draw,
  }) async {
    final fence = LabL1DispatchFence(labDirectory);
    await fence.requireClear();
    await _requireRegular(sorted);
    await _requireRegular(draw);
    if (await FileSystemEntity.identical(sorted.path, draw.path)) {
      throw StateError('L1_SEP_OCT_SOURCE_ROLE_ALIAS');
    }
    await _verify(sorted, LabSepOctSource.sorted);
    await _verify(draw, LabSepOctSource.draw);
    await fence.requireClear();
    return const LabSepOctPairCustody._();
  }
}
