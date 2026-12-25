package me.movenext.flutter_pdf_text

import java.util.Collections

/**
 * Pure bounded positive collector for the future SepOct typed native session.
 * The caller must open each role-pinned snapshot and render from that
 * same read-only descriptor. Sequential probes avoid two resident renderers.
 * Host text tests do not prove Android or authorize terminal publication.
 */
internal object LabL1SepOctPositiveCollector {
  data class Positive internal constructor(
    val candidate: String,
    val drawSource: LabL1PeriodSourceIdentity.SepOctPinned,
    val sortedSource: LabL1PeriodSourceIdentity.SepOctPinned,
    val drawPage: Int,
    val sortedPage: Int,
    val sortedPagesRead: Int,
    val drawTokens: List<String>,
    val sortedTokens: List<String>
  )

  internal data class DrawEvidence(
    val request: LabL1SepOctDualDispatch.Request,
    val source: LabL1PeriodSourceIdentity.SepOctPinned,
    val pageCount: Int,
    val tokens: List<String>
  )
  internal data class SortedEvidence(
    val request: LabL1SepOctDualDispatch.Request,
    val source: LabL1PeriodSourceIdentity.SepOctPinned,
    val pageCount: Int,
    val page: Int,
    val reads: Int,
    val tokens: List<String>
  )

  private val identity = LabL1PeriodSourceIdentity
  private val drawRole = LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER
  private val sortedRole = LabL1PeriodSourceIdentity.SepOctRole.SORTED
  private val full10 = Regex("[A-Z]{2}[0-9]{8}")

  private fun requireSource(
    request: LabL1SepOctDualDispatch.Request,
    source: LabL1PeriodSourceIdentity.SepOctPinned,
    pageCount: Int,
    role: LabL1PeriodSourceIdentity.SepOctRole
  ) {
    val expected = identity.requireSepOctPinned(identity.sepOctPeriod,
      identity.cloud500Tier, role)
    if (source != expected || pageCount != expected.pageCount ||
        request.drawPage !in 1..pageCount ||
        !full10.matches(request.candidate)) {
      throw IllegalStateException("L1_SEP_OCT_POSITIVE_IDENTITY_HOLD")
    }
  }

  private fun immutable(tokens: List<String>): List<String> =
    Collections.unmodifiableList(ArrayList(tokens))

  fun collectDraw(
    request: LabL1SepOctDualDispatch.Request,
    source: LabL1PeriodSourceIdentity.SepOctPinned,
    pageCount: Int,
    read: (Int) -> String
  ): DrawEvidence {
    requireSource(request, source, pageCount, drawRole)
    val tokens = LabL1MayJuneDrawPage.extract(read(request.drawPage))
    if (request.candidate !in tokens) {
      throw IllegalStateException("L1_SEP_OCT_POSITIVE_MISS_HOLD")
    }
    return DrawEvidence(request, source, pageCount, immutable(tokens))
  }

  fun collectSorted(
    request: LabL1SepOctDualDispatch.Request,
    source: LabL1PeriodSourceIdentity.SepOctPinned,
    pageCount: Int,
    read: (Int) -> String
  ): SortedEvidence {
    requireSource(request, source, pageCount, sortedRole)
    var reads = 0
    val match = LabL1MayJuneSortedSearch.findSepOct(
      request.candidate, pageCount, source) { page ->
      reads += 1
      read(page)
    } ?: throw IllegalStateException("L1_SEP_OCT_POSITIVE_MISS_HOLD")
    return SortedEvidence(request, source, pageCount, match.page, reads,
      immutable(match.tokens))
  }

  /** Combine only same-request, exact-role positive evidence; never a miss. */
  fun combine(
    request: LabL1SepOctDualDispatch.Request,
    draw: DrawEvidence,
    sorted: SortedEvidence
  ): Positive {
    requireSource(request, draw.source, draw.pageCount, drawRole)
    requireSource(request, sorted.source, sorted.pageCount, sortedRole)
    fun valid(tokens: List<String>, requireSorted: Boolean): Boolean =
      tokens.size == 50 && tokens.toSet().size == 50 &&
        tokens.all { full10.matches(it) } && request.candidate in tokens &&
        (!requireSorted || tokens.zipWithNext().all { (a, b) -> a < b })
    if (draw.request != request || sorted.request != request ||
        sorted.page !in 1..sorted.pageCount ||
        sorted.reads !in 1..LabL1MayJuneSortedSearch.maxPagesRead ||
        !valid(draw.tokens, false) || !valid(sorted.tokens, true)) {
      throw IllegalStateException("L1_SEP_OCT_POSITIVE_EVIDENCE_HOLD")
    }
    return Positive(request.candidate, draw.source, sorted.source, request.drawPage,
      sorted.page, sorted.reads, immutable(draw.tokens), immutable(sorted.tokens))
  }

  fun collect(
    request: LabL1SepOctDualDispatch.Request,
    drawSource: LabL1PeriodSourceIdentity.SepOctPinned,
    sortedSource: LabL1PeriodSourceIdentity.SepOctPinned,
    drawPageCount: Int,
    sortedPageCount: Int,
    readDraw: (Int) -> String,
    readSorted: (Int) -> String
  ): Positive {
    // Keep prior combined entry's no-read-on-either-identity-error contract.
    requireSource(request, drawSource, drawPageCount, drawRole)
    requireSource(request, sortedSource, sortedPageCount, sortedRole)
    val draw = collectDraw(request, drawSource, drawPageCount, readDraw)
    val sorted = collectSorted(request, sortedSource, sortedPageCount, readSorted)
    return combine(request, draw, sorted)
  }
}
