package me.movenext.flutter_pdf_text

import java.io.File
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class LabL1SepOctSequentialEvidenceTest {
  private val identity = LabL1PeriodSourceIdentity
  private val draw = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val sorted = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val request = LabL1SepOctDualDispatch.Request("EK00003000", 1)

  @Test fun sequentialRealHostTextRetainsDetachedTypedEvidence() {
    val path = System.getenv("LAB_C500_POSITIVE_FIXTURE_DIR")
    assumeTrue(path != null)
    val root = File(path!!)
    var drawOpen = false
    var sortedOpen = false
    drawOpen = true
    val d = LabL1SepOctPositiveCollector.collectDraw(request, draw, 87000) {
      assertTrue(drawOpen)
      assertFalse(sortedOpen)
      File(root, "draw-" + it + ".txt").readText()
    }
    drawOpen = false
    sortedOpen = true
    val s = LabL1SepOctPositiveCollector.collectSorted(request, sorted, 87000) {
      assertFalse(drawOpen)
      assertTrue(sortedOpen)
      File(root, "sorted-" + it + ".txt").readText()
    }
    sortedOpen = false
    val result = LabL1SepOctPositiveCollector.combine(request, d, s)
    assertEquals(1, result.drawPage)
    assertEquals(2850, result.sortedPage)
    assertEquals(16, result.sortedPagesRead)
    assertEquals(50, result.drawTokens.size)
    assertEquals(50, result.sortedTokens.size)
    assertThrows(UnsupportedOperationException::class.java) {
      (d.tokens as MutableList<String>).clear()
    }
    assertThrows(UnsupportedOperationException::class.java) {
      (result.sortedTokens as MutableList<String>).clear()
    }
  }

  @Test fun cannotCombineWrongRequestRoleCountOrTokens() {
    val tokens = (2990..3039).map { "EK" + it.toString().padStart(8, '0') }
    val d = LabL1SepOctPositiveCollector.DrawEvidence(request, draw, 87000, tokens)
    val s = LabL1SepOctPositiveCollector.SortedEvidence(request, sorted, 87000, 2850, 16, tokens)
    assertEquals(2850, LabL1SepOctPositiveCollector.combine(request, d, s).sortedPage)
    for (bad in listOf(
      s.copy(request = request.copy(drawPage = 2)), s.copy(source = draw),
      s.copy(pageCount = 77000), s.copy(page = 87001), s.copy(reads = 18),
      s.copy(tokens = tokens.reversed()), s.copy(tokens = listOf(request.candidate))
    )) {
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctPositiveCollector.combine(request, d, bad)
      }
    }
  }
}
