package me.movenext.flutter_pdf_text

/**
 * V5 Dart terminal contract, diagnostic only. Serialization does not prove
 * point-of-use custody or process cleanup. The isolated service must publish
 * only after its existing lease/cleanup fence, never directly from a callback.
 */
internal object LabL1MayJunePositiveReceipt {
  const val maxBytes = 4096
  private val requestPattern = Regex("[0-9]{1,24}")
  private val safeAscii = Regex("[A-Za-z0-9_]+")

  internal fun requireRequestId(requestId: String) {
    require(requestPattern.matches(requestId)) { "L1_OWNER_DUAL_RECEIPT_REQUEST_INVALID" }
  }

  /** Reuse the Oracle's validation; do not create a second award algorithm. */
  internal fun encode(
    requestId: String, candidate: String, drawPage: Int,
    outcome: LabL1MayJuneDualPdfOracle.Outcome,
    draw: LabL1MayJuneDualPdfOracle.Probe,
    sorted: LabL1MayJuneDualPdfOracle.Probe
  ): String {
    requireRequestId(requestId)
    LabL1MayJunePlatformPositiveSession.requireRequest(candidate, drawPage)
    val d = LabL1MayJunePlatformPositiveSession.immutableEvidence(draw)
    val s = LabL1MayJunePlatformPositiveSession.immutableEvidence(sorted)
    val oracle = LabL1MayJuneDualPdfOracle
    val checked = oracle.positive(d, s) { source ->
      val pin = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(source.role)
      source.bytes == pin.first && source.sha256 == pin.second
    }
    require(checked is LabL1MayJuneDualPdfOracle.Outcome.PositiveCandidate &&
      outcome == checked && checked.candidate == candidate &&
      checked.drawOrderPage == drawPage && checked.authority == "LAB_DIAGNOSTIC_ONLY") {
      "L1_OWNER_DUAL_RECEIPT_EVIDENCE_HOLD"
    }
    val fields = linkedMapOf<String, Any>(
      "request_id" to requestId,
      "candidate" to candidate,
      "draw_page" to drawPage,
      "draw_sha256" to d.source.sha256,
      "sorted_sha256" to s.source.sha256,
      "status" to "complete",
      "stage" to "L1_OWNER_DUAL_POSITIVE_COMPLETE",
      "authority" to "LAB_DIAGNOSTIC_ONLY",
      "global_not_win" to "HOLD",
      "page_count" to d.pageCount,
      "draw_pages_read" to d.pagesRead,
      "sorted_page" to checked.sortedPage,
      "sorted_pages_read" to s.pagesRead,
      "draw_extraction_complete" to d.extractionComplete,
      "sorted_extraction_complete" to s.extractionComplete,
      "draw_tokens" to d.pageTokens,
      "sorted_tokens" to s.pageTokens)
    // The schema admits only validated ASCII identifiers, integers and
    // booleans. No arbitrary strings, paths or caller JSON.
    val json = fields.entries.joinToString(",", "{", "}") { (key, value) ->
      quote(key) + ":" + literal(value)
    }
    require(json.toByteArray(Charsets.UTF_8).size <= maxBytes) {
      "L1_OWNER_DUAL_RECEIPT_SIZE_HOLD"
    }
    return json
  }

  private fun quote(value: String): String {
    require(safeAscii.matches(value)) { "L1_OWNER_DUAL_RECEIPT_ASCII_HOLD" }
    return "\"$value\""
  }

  private fun literal(value: Any): String = when (value) {
    is String -> quote(value)
    is Int, is Boolean -> value.toString()
    is List<*> -> value.joinToString(",", "[", "]") {
      quote(it as? String ?: throw IllegalArgumentException("L1_OWNER_DUAL_RECEIPT_TOKEN_HOLD"))
    }
    else -> throw IllegalArgumentException("L1_OWNER_DUAL_RECEIPT_TYPE_HOLD")
  }
}
