package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption
import java.nio.file.StandardOpenOption

/** V7 sorted-only bounded interior-gap diagnostic; never global NOT_WIN. */
internal object LabL1SepOctGapDispatch {
  private const val prefix = "LAB_SEP_OCT_SORTED"
  private val command = Regex("LAB_SEP_OCT_SORTED_GAP:([A-Z]{2}[0-9]{8})")
  private val invoice = Regex("[A-Z]{2}[0-9]{8}")
  private val requestPattern = Regex("[0-9]{1,24}")
  private const val markerLimit = 512
  private const val receiptLimit = 4096

  fun parse(raw: String): String? {
    if (!raw.startsWith(prefix)) return null
    return command.matchEntire(raw)?.groupValues?.get(1)
      ?: throw IllegalStateException("L1_SEP_OCT_GAP_COMMAND_HOLD")
  }

  private fun pin() = LabL1PeriodSourceIdentity.requireSepOctPinned(
    LabL1PeriodSourceIdentity.sepOctPeriod, LabL1PeriodSourceIdentity.cloud500Tier,
    LabL1PeriodSourceIdentity.SepOctRole.SORTED)

  private fun fields(candidate: String, requestId: String): LinkedHashMap<String, Any> {
    require(invoice.matches(candidate) && requestPattern.matches(requestId))
    val p = pin()
    return linkedMapOf(
      "version" to 7, "operation" to "sep_oct_sorted_gap",
      "period" to p.period, "tier" to p.tier,
      "descriptor_version" to p.descriptorVersion,
      "parser_version" to LabL1PeriodSourceIdentity.parserVersion,
      "candidate" to candidate, "request_id" to requestId,
      "sorted_role" to p.role.name, "sorted_bytes" to p.bytes,
      "sorted_sha256" to p.sha256, "page_count" to p.pageCount
    )
  }

  private fun literal(value: Any): String = when (value) {
    is String -> {
      require(Regex("[A-Za-z0-9_-]+").matches(value))
      '"' + value + '"'
    }
    is Int, is Long, is Boolean -> value.toString()
    is List<*> -> value.joinToString(",", "[", "]") { literal(requireNotNull(it)) }
    else -> error("L1_SEP_OCT_GAP_WIRE_INVALID")
  }
  private fun encode(fields: LinkedHashMap<String, Any>): String =
    fields.entries.joinToString(",", "{", "}\n") {
      '"' + it.key + '"' + ":" + literal(it.value)
    }

  internal fun expectedMarker(candidate: String, requestId: String): String =
    encode(fields(candidate, requestId)).also {
      require(it.toByteArray(Charsets.UTF_8).size <= markerLimit)
    }

  fun requireMarker(filesRoot: File, candidate: String, requestId: String) {
    val expected = expectedMarker(candidate, requestId).toByteArray(Charsets.UTF_8)
    val lab = File(filesRoot.canonicalFile, "issue13_cloud500_diag")
    val marker = File(lab, "l1-native-inflight.json")
    fun invalid(): Nothing = throw IllegalStateException("L1_SEP_OCT_GAP_MARKER_HOLD")
    if (!lab.isDirectory || lab.canonicalFile != lab || Files.isSymbolicLink(lab.toPath()) ||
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

  fun admit(filesRoot: File, cacheRoot: File, sortedPath: String, resultPath: String,
            requestId: String, candidate: String): File {
    requireMarker(filesRoot, candidate, requestId)
    LabL1SepOctPlatformPositiveSession.requirePrivateSortedSource(
      File(sortedPath), filesRoot, cacheRoot)
    return LabL1DrawResultPath.requireNew(filesRoot, resultPath, requestId)
  }

  internal fun encodeClosedReceipt(candidate: String, requestId: String,
                                   gap: LabL1SepOctSortedGapSearch.Gap): String {
    val fields = fields(candidate, requestId)
    val tokens = gap.tokens
    val upperIndex = tokens.indexOf(gap.upper)
    require(gap.candidate == candidate && gap.source == pin() &&
      gap.page in 1..pin().pageCount && gap.reads in 1..LabL1MayJuneSortedSearch.maxPagesRead &&
      tokens.size == 50 && tokens.toSet().size == 50 && tokens.all { invoice.matches(it) } &&
      tokens.zipWithNext().all { (a, b) -> a < b } && candidate !in tokens &&
      upperIndex > 0 && tokens[upperIndex - 1] == gap.lower &&
      gap.lower < candidate && candidate < gap.upper) { "L1_SEP_OCT_GAP_EVIDENCE_HOLD" }
    fields.putAll(linkedMapOf(
      "status" to "complete", "stage" to "L1_SEP_OCT_SORTED_GAP_COMPLETE",
      "authority" to "LAB_BOUNDED_INTERIOR_GAP_ONLY", "global_not_win" to "HOLD",
      "renderer_closed" to true, "lease_released" to true,
      "sorted_page" to gap.page, "sorted_pages_read" to gap.reads,
      "lower_token" to gap.lower, "upper_token" to gap.upper,
      "sorted_tokens" to tokens.toList()
    ))
    return encode(fields).also { require(it.toByteArray(Charsets.UTF_8).size <= receiptLimit) }
  }

  fun terminalAfterCleanup(filesRoot: File, safeResult: File, requestId: String,
      candidate: String, gap: LabL1SepOctSortedGapSearch.Gap,
      lease: LabL1NativeProbeLease, custody: LabL1NativeResultCustody): () -> Unit {
    check(lease.isActive()) { "L1_SEP_OCT_GAP_LEASE_NOT_ACTIVE_HOLD" }
    val detached = gap.copy(tokens = gap.tokens.toList())
    return {
      check(!lease.isActive()) { "L1_SEP_OCT_GAP_LEASE_ACTIVE_HOLD" }
      requireMarker(filesRoot, candidate, requestId)
      val raw = encodeClosedReceipt(candidate, requestId, detached)
      check(custody.publish(safeResult.path, "complete", raw)) {
        "L1_SEP_OCT_GAP_TERMINAL_HOLD"
      }
    }
  }
}
