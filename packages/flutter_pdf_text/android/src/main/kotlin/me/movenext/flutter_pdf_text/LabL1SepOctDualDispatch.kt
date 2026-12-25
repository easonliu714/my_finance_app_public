package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.StandardOpenOption

/** V6 wire, channel/worker admission and staged terminal custody. */
internal object LabL1SepOctDualDispatch {
  private const val markerLimit = 1024
  private const val receiptLimit = 4096
  private val invoice = Regex("[A-Z]{2}[0-9]{8}")
  private val requestIdPattern = Regex("[0-9]{1,24}")
  data class Request(val candidate: String, val drawPage: Int)

  private const val prefix = "LAB_SEP_OCT"
  private val command = Regex("LAB_SEP_OCT_DUAL_POSITIVE:([A-Z]{2}[0-9]{8}):([1-9][0-9]{0,4})")

  /** Reserved prefix never falls through to a legacy renderer. */
  fun parse(raw: String): Request? {
    if (!raw.startsWith(prefix)) return null
    val match = command.matchEntire(raw)
      ?: throw IllegalStateException("L1_SEP_OCT_COMMAND_HOLD")
    val page = match.groupValues[2].toInt()
    val pin = LabL1PeriodSourceIdentity.requireSepOctPinned(
      LabL1PeriodSourceIdentity.sepOctPeriod, LabL1PeriodSourceIdentity.cloud500Tier,
      LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
    if (page !in 1..pin.pageCount) {
      throw IllegalStateException("L1_SEP_OCT_COMMAND_HOLD")
    }
    return Request(match.groupValues[1], page)
  }

  /** The plugin AND worker each enforce the same exact V6 marker and new receipt. */
  fun admit(
    filesRoot: File, cacheRoot: File, drawPath: String, sortedPath: String,
    resultPath: String, requestId: String, request: Request
  ): File {
    check(drawPath.isNotBlank() && sortedPath.isNotBlank()) {
      "L1_SEP_OCT_SOURCE_PATH_HOLD"
    }
    requireMarker(filesRoot, request, requestId)
    LabL1SepOctPlatformPositiveSession.requireDistinctPrivateSources(
      File(drawPath), File(sortedPath), filesRoot, cacheRoot)
    return LabL1DrawResultPath.requireNew(filesRoot, resultPath, requestId)
  }

  /**
   * Construct the V6 terminal callback from renderer-owned detached evidence.
   * Service calls it ONLY in the existing finish callback after runProbe
   * returned and heartbeat/descriptor cleanup succeeded.
   */
  fun terminalAfterCleanup(
    filesRoot: File, safeResult: File, requestId: String, request: Request,
    positive: LabL1SepOctPositiveCollector.Positive,
    lease: LabL1NativeProbeLease, custody: LabL1NativeResultCustody
  ): () -> Unit {
    check(lease.isActive()) { "L1_SEP_OCT_LEASE_NOT_ACTIVE_HOLD" }
    val period = LabL1PeriodSourceIdentity.sepOctPeriod
    val tier = LabL1PeriodSourceIdentity.cloud500Tier
    val draw = LabL1PeriodSourceIdentity.requireSepOctPinned(
      period, tier, LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
    val sorted = LabL1PeriodSourceIdentity.requireSepOctPinned(
      period, tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
    check(positive.candidate == request.candidate && positive.drawPage == request.drawPage &&
      positive.drawSource == draw && positive.sortedSource == sorted) {
      "L1_SEP_OCT_POSITIVE_EVIDENCE_HOLD"
    }
    // Snapshot token lists detached before handing off to deferred callback.
    val drawTokens = positive.drawTokens.toList()
    val sortedTokens = positive.sortedTokens.toList()
    val sortedPage = positive.sortedPage
    val reads = positive.sortedPagesRead
    return {
      // Under the existing lease monitor, no new worker can yet acquire.
      check(!lease.isActive()) { "L1_SEP_OCT_LEASE_ACTIVE_HOLD" }
      requireMarker(filesRoot, request, requestId)
      val raw = encodeClosedReceipt(request, requestId, sortedPage, reads,
        drawTokens, sortedTokens)
      check(custody.publish(safeResult.path, "complete", raw)) {
        "L1_SEP_OCT_TERMINAL_CUSTODY_HOLD"
      }
    }
  }

  private fun fields(request: Request, requestId: String): LinkedHashMap<String, Any> {
    val period = LabL1PeriodSourceIdentity.sepOctPeriod
    val tier = LabL1PeriodSourceIdentity.cloud500Tier
    val draw = LabL1PeriodSourceIdentity.requireSepOctPinned(
      period, tier, LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
    val sorted = LabL1PeriodSourceIdentity.requireSepOctPinned(
      period, tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
    require(invoice.matches(request.candidate) &&
      request.drawPage in 1..draw.pageCount &&
      requestIdPattern.matches(requestId)) { "L1_SEP_OCT_COMMAND_HOLD" }
    return linkedMapOf(
      "version" to 6,
      "operation" to "sep_oct_dual_positive",
      "period" to period,
      "tier" to tier,
      "descriptor_version" to draw.descriptorVersion,
      "parser_version" to LabL1PeriodSourceIdentity.parserVersion,
      "candidate" to request.candidate,
      "draw_page" to request.drawPage,
      "request_id" to requestId,
      "draw_role" to draw.role.name,
      "draw_bytes" to draw.bytes,
      "draw_sha256" to draw.sha256,
      "sorted_role" to sorted.role.name,
      "sorted_bytes" to sorted.bytes,
      "sorted_sha256" to sorted.sha256,
      "page_count" to draw.pageCount
    )
  }

  // Every string passed here is a fixed ASCII pin or strictly validated token.
  private fun literal(value: Any): String = when (value) {
    is String -> {
      require(Regex("[A-Za-z0-9_-]+").matches(value))
      '"' + value + '"'
    }
    is Int, is Long, is Boolean -> value.toString()
    is List<*> -> value.joinToString(",", "[", "]") { literal(requireNotNull(it)) }
    else -> error("L1_SEP_OCT_WIRE_VALUE_INVALID")
  }

  private fun encode(fields: LinkedHashMap<String, Any>): String =
    fields.entries.joinToString(",", "{", "}\n") {
      '"' + it.key + '"' + ":" + literal(it.value)
    }

  internal fun expectedMarker(request: Request, requestId: String): String {
    val raw = encode(fields(request, requestId))
    require(raw.toByteArray(Charsets.UTF_8).size <= markerLimit)
    return raw
  }

  fun requireMarker(filesRoot: File, request: Request, requestId: String) {
    val expected = expectedMarker(request, requestId).toByteArray(Charsets.UTF_8)
    val lab = File(filesRoot.canonicalFile, "issue13_cloud500_diag")
    val marker = File(lab, "l1-native-inflight.json")
    fun invalid(): Nothing = throw IllegalStateException("L1_SEP_OCT_MARKER_HOLD")
    if (!lab.isDirectory || lab.canonicalFile != lab ||
        Files.isSymbolicLink(lab.toPath()) ||
        !Files.isRegularFile(marker.toPath(), LinkOption.NOFOLLOW_LINKS) ||
        marker.canonicalFile != marker) invalid()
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

  /** Wire encoder for TEST and future isolated worker use after actual
   * renderer close and lease cleanup. Not itself evidence those happened.
   * The actual worker only calls through terminalAfterCleanup after lease finish;
   */
  internal fun encodeClosedReceipt(
    request: Request, requestId: String, sortedPage: Int, sortedPagesRead: Int,
    drawTokens: List<String>, sortedTokens: List<String>
  ): String {
    val values = fields(request, requestId)
    val pageCount = values["page_count"] as Int
    fun valid(tokens: List<String>, sorted: Boolean): Boolean =
      tokens.size == 50 && tokens.all { invoice.matches(it) } &&
        tokens.toSet().size == 50 && request.candidate in tokens &&
        (!sorted || tokens.zipWithNext().all { (a, b) -> a < b })
    require(sortedPage in 1..pageCount && sortedPagesRead in 1..17 &&
      valid(drawTokens, false) && valid(sortedTokens, true)) {
      "L1_SEP_OCT_RECEIPT_HOLD"
    }
    values.putAll(linkedMapOf(
      "status" to "complete",
      "stage" to "L1_SEP_OCT_DUAL_POSITIVE_COMPLETE",
      "authority" to "LAB_DIAGNOSTIC_ONLY",
      "global_not_win" to "HOLD",
      "renderer_closed" to true,
      "lease_released" to true,
      "draw_pages_read" to 1,
      "sorted_page" to sortedPage,
      "sorted_pages_read" to sortedPagesRead,
      "draw_extraction_complete" to true,
      "sorted_extraction_complete" to true,
      "draw_tokens" to drawTokens.toList(),
      "sorted_tokens" to sortedTokens.toList()
    ))
    val raw = encode(values)
    require(raw.toByteArray(Charsets.UTF_8).size <= receiptLimit)
    return raw
  }
}
