package me.movenext.flutter_pdf_text

import java.io.File
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class LabL1SepOctSortedGapSearchTest {
  private val identity = LabL1PeriodSourceIdentity
  private val sorted = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val candidate = "EJ00000471"

  @Test fun actualOfficialSortedPagePathFindsInteriorGapWithoutDrawReads() {
    val dir = System.getenv("LAB_C500_NEGATIVE_FIXTURE_DIR")
    assumeTrue(dir != null)
    val reads = mutableListOf<Int>()
    val gap = LabL1SepOctSortedGapSearch.find(candidate, 87000, sorted) {
      reads.add(it)
      File(dir!!, "sorted-" + it + ".txt").readText()
    }
    assertEquals(listOf(43500,21750,10875,5437,2718,1359,679,339,169,84,42,21,10,5,2,1), reads)
    assertEquals(1, gap.page)
    assertEquals(16, gap.reads)
    assertEquals("EJ00000470", gap.lower)
    assertEquals("EJ00002358", gap.upper)
    assertEquals(50, gap.tokens.size)
    assertFalse(candidate in gap.tokens)
  }

  @Test fun invalidRoleCountAndPresentTargetRemainHold() {
    val draw = identity.requireSepOctPinned(identity.sepOctPeriod,
      identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
    for ((pin, count) in listOf(draw to 87000, sorted to 77000)) {
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctSortedGapSearch.find(candidate, count, pin) { error("reader invoked") }
      }
    }
    val tokens = (450..499).map { "EJ" + it.toString().padStart(8, '0') }
    assertThrows(IllegalStateException::class.java) {
      LabL1SepOctSortedGapSearch.find(candidate, 87000, sorted) { tokens.joinToString("\n") }
    }
  }

  @Test fun strictInteriorGapNotPartialUnsortedOrUnbracketed() {
    val tokens = ((440..470) + (2358..2376)).map { "EJ" + it.toString().padStart(8, '0') }
    val gap = LabL1SepOctSortedGapSearch.find(candidate, 87000, sorted) {
      tokens.joinToString("\n")
    }
    assertEquals("EJ00000470", gap.lower)
    assertEquals("EJ00002358", gap.upper)
    assertEquals(1, gap.reads)
    for (text in listOf(tokens.dropLast(1), tokens.reversed(), tokens.map { "ZZ" + it.substring(2) })) {
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctSortedGapSearch.find(candidate, 87000, sorted) { text.joinToString("\n") }
      }
    }
  }
}
