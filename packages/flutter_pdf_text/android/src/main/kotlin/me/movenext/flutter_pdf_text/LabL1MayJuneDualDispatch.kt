package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.StandardOpenOption

/** V5 worker admission, independent of Flutter's in-memory UI state. */
internal object LabL1MayJuneDualDispatch {
  private const val prefix = "LAB_MAY_JUNE_DUAL_POSITIVE"
  private val command = Regex("LAB_MAY_JUNE_DUAL_POSITIVE:([A-Z]{2}[0-9]{8}):([1-9][0-9]{0,4})")
  private const val markerLimit = 512
  data class Request(val candidate: String, val drawPage: Int)

  fun parse(raw: String): Request? {
    if (!raw.startsWith(prefix)) return null
    val match = command.matchEntire(raw)
      ?: throw IllegalStateException("L1_OWNER_DUAL_COMMAND_HOLD")
    val page = match.groupValues[2].toInt()
    LabL1MayJunePlatformPositiveSession.requireRequest(match.groupValues[1], page)
    return Request(match.groupValues[1], page)
  }

  // Match the exact ordered jsonEncode(record) + LF emitted by Dart V5.
  // No permissive JSON parser, duplicate keys, torn records or extra fields.
  // A format change must update both sides; unexpected records stay HOLD.
  internal fun expectedMarker(request: Request, requestId: String): String {
    LabL1MayJunePositiveReceipt.requireRequestId(requestId)
    LabL1MayJunePlatformPositiveSession.requireRequest(request.candidate, request.drawPage)
    val draw = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(
      LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER).second
    val sorted = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(
      LabL1MayJuneDualPdfOracle.Role.SORTED).second
    val candidate = request.candidate
    val page = request.drawPage
    return """{"version":5,"operation":"may_june_dual_positive","candidate":"$candidate","draw_page":$page,"request_id":"$requestId","draw_sha256":"$draw","sorted_sha256":"$sorted"}""" + "\n"
  }

  fun requireMarker(filesRoot: File, request: Request, requestId: String) {
    val expected = expectedMarker(request, requestId).toByteArray(Charsets.UTF_8)
    val lab = File(filesRoot.canonicalFile, "issue13_cloud500_diag")
    val marker = File(lab, "l1-native-inflight.json")
    fun invalid(): Nothing = throw IllegalStateException("L1_OWNER_DUAL_MARKER_HOLD")
    if (!lab.isDirectory || lab.canonicalFile != lab ||
        Files.isSymbolicLink(lab.toPath()) ||
        !Files.isRegularFile(marker.toPath(), LinkOption.NOFOLLOW_LINKS) ||
        marker.canonicalFile != marker) invalid()
    // Bounded read, refusing symlinks at open as well as preflight.
    val bytes = ByteArray(markerLimit + 1)
    var total = 0
    Files.newInputStream(marker.toPath(), StandardOpenOption.READ, LinkOption.NOFOLLOW_LINKS).use { input ->
      while (total < bytes.size) {
        val n = input.read(bytes, total, bytes.size - total)
        if (n < 0) break
        if (n == 0) invalid()
        total += n
      }
    }
    if (total > markerLimit || !bytes.copyOf(total).contentEquals(expected)) invalid()
  }

  /**
   * Validate channel extras without touching receipts or reserving a second
   * marker. Legacy callers must omit the dual-only extra entirely.
   * Actual role-pinned bytes remain the isolated worker's authority.
   */
  fun admitChannel(
    filesRoot: File,
    drawPath: String,
    resultPath: String,
    requestId: String,
    raw: String,
    hasSortedPath: Boolean,
    sortedPathArgument: Any?
  ): String? {
    val dual = parse(raw)
    if (dual == null) {
      check(!hasSortedPath) { "L1_OWNER_DUAL_COMMAND_HOLD" }
      return null
    }
    val sortedPath = sortedPathArgument as? String
    check(hasSortedPath && !sortedPath.isNullOrBlank() && drawPath.isNotBlank()) {
      "L1_OWNER_DUAL_SOURCE_HOLD"
    }
    check(File(drawPath).canonicalFile != File(sortedPath).canonicalFile) {
      "L1_OWNER_DUAL_SOURCE_HOLD"
    }
    requireMarker(filesRoot, dual, requestId)
    LabL1DrawResultPath.requireNew(filesRoot, resultPath, requestId)
    return sortedPath
  }

  fun requireBounded(payload: String): String {
    require(payload.toByteArray(Charsets.UTF_8).size <= LabL1MayJunePositiveReceipt.maxBytes) {
      "L1_OWNER_DUAL_RECEIPT_SIZE_HOLD"
    }
    return payload
  }
}
