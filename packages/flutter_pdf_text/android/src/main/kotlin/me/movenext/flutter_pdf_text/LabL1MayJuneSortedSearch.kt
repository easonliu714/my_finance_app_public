package me.movenext.flutter_pdf_text

/** Bounded positive-only lookup. A sampled miss is never global absence. */
internal object LabL1MayJuneSortedSearch {
  private const val prefix = "LAB_MAY_JUNE_SORTED_SEARCH"
  private val command = Regex("^LAB_MAY_JUNE_SORTED_SEARCH:([A-Z]{2}[0-9]{8})$")
  private val full10 = Regex("[A-Z]{2}[0-9]{8}")
  const val maxPagesRead = 17

  data class Match(val page: Int, val tokens: List<String>)

  fun requestedCandidate(raw: String): String? {
    if (!raw.startsWith(prefix)) return null
    return command.matchEntire(raw)?.groupValues?.get(1)
      ?: throw IllegalStateException("L1_OWNER_SORTED_CANDIDATE_INVALID")
  }

  fun find(candidate: String, pageCount: Int, readText: (Int) -> String): Match? {
    if (!full10.matches(candidate) ||
        pageCount != LabL1MayJuneOwnerAttestedBytePair.expectedPageCount) {
      throw IllegalStateException("L1_OWNER_SORTED_IDENTITY_INVALID")
    }
    return findBounded(candidate, pageCount, readText)
  }

  /** Explicit new fixed role and exact renderer count; never changes old admission. */
  fun findSepOct(
    candidate: String, pageCount: Int,
    source: LabL1PeriodSourceIdentity.SepOctPinned,
    readText: (Int) -> String
  ): Match? {
    val expected = LabL1PeriodSourceIdentity.requireSepOctPinned(
      LabL1PeriodSourceIdentity.sepOctPeriod,
      LabL1PeriodSourceIdentity.cloud500Tier,
      LabL1PeriodSourceIdentity.SepOctRole.SORTED)
    if (source != expected || pageCount != expected.pageCount ||
        !full10.matches(candidate)) {
      throw IllegalStateException("L1_SEP_OCT_SORTED_IDENTITY_HOLD")
    }
    return findBounded(candidate, pageCount, readText)
  }

  private fun findBounded(
    candidate: String, pageCount: Int, readText: (Int) -> String
  ): Match? {
    var low = 1
    var high = pageCount
    var reads = 0
    while (low <= high) {
      if (++reads > maxPagesRead) {
        throw IllegalStateException("L1_OWNER_SORTED_READ_BUDGET_HOLD")
      }
      val middle = low + ((high - low) shr 1)
      // Strict extraction preserves source order. Do not sort invalid evidence
      // into apparently valid order or accept partial/duplicate tokens.
      val tokens = LabL1MayJuneDrawPage.extract(readText(middle))
      if (!tokens.zipWithNext().all { (a, b) -> a < b }) {
        throw IllegalStateException("L1_OWNER_SORTED_ORDER_HOLD")
      }
      when {
        candidate < tokens.first() -> high = middle - 1
        candidate > tokens.last() -> low = middle + 1
        candidate in tokens -> return Match(middle, tokens)
        else -> return null
      }
    }
    return null
  }
}
