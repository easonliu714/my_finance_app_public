package me.movenext.flutter_pdf_text

import java.util.Collections

/** Sorted-only bounded interior-gap diagnostic. Never global absence authority. */
internal object LabL1SepOctSortedGapSearch {
  internal data class Gap(
    val candidate: String,
    val source: LabL1PeriodSourceIdentity.SepOctPinned,
    val page: Int,
    val reads: Int,
    val lower: String,
    val upper: String,
    val tokens: List<String>
  )
  private val full10 = Regex("[A-Z]{2}[0-9]{8}")

  fun find(
    candidate: String,
    pageCount: Int,
    source: LabL1PeriodSourceIdentity.SepOctPinned,
    readText: (Int) -> String
  ): Gap {
    val identity = LabL1PeriodSourceIdentity
    val expected = identity.requireSepOctPinned(identity.sepOctPeriod,
      identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
    if (source != expected || pageCount != expected.pageCount ||
        !full10.matches(candidate)) {
      throw IllegalStateException("L1_SEP_OCT_GAP_IDENTITY_HOLD")
    }
    var low = 1
    var high = pageCount
    var reads = 0
    while (low <= high) {
      if (++reads > LabL1MayJuneSortedSearch.maxPagesRead) {
        throw IllegalStateException("L1_SEP_OCT_GAP_BUDGET_HOLD")
      }
      val middle = low + ((high - low) shr 1)
      val tokens = LabL1MayJuneDrawPage.extract(readText(middle))
      if (!tokens.zipWithNext().all { (a, b) -> a < b }) {
        throw IllegalStateException("L1_SEP_OCT_GAP_ORDER_HOLD")
      }
      when {
        candidate < tokens.first() -> high = middle - 1
        candidate > tokens.last() -> low = middle + 1
        candidate in tokens -> throw IllegalStateException("L1_SEP_OCT_GAP_CANDIDATE_PRESENT_HOLD")
        else -> {
          val index = tokens.indexOfFirst { it > candidate }
          if (index <= 0 || !(tokens[index - 1] < candidate && candidate < tokens[index])) {
            throw IllegalStateException("L1_SEP_OCT_GAP_NEIGHBORS_HOLD")
          }
          return Gap(candidate, source, middle, reads, tokens[index - 1], tokens[index],
            Collections.unmodifiableList(ArrayList(tokens)))
        }
      }
    }
    // Outside source range or a cross-page gap is unresolved, not proof.
    throw IllegalStateException("L1_SEP_OCT_GAP_UNBRACKETED_HOLD")
  }
}
