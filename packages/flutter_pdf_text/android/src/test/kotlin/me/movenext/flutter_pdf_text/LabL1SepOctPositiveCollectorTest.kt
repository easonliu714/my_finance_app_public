package me.movenext.flutter_pdf_text

import java.io.File
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class LabL1SepOctPositiveCollectorTest {
  private val identity = LabL1PeriodSourceIdentity
  private val draw = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val sorted = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val request = LabL1SepOctDualDispatch.Request("EK00003000", 1)

  @Test fun actualOfficialHostPageTextPositiveUsesBoundedExistingBinarySearch() {
    val path = System.getenv("LAB_C500_POSITIVE_FIXTURE_DIR")
    assumeTrue(path != null)
    val root = File(path!!)
    val drawReads = mutableListOf<Int>()
    val sortedReads = mutableListOf<Int>()
    val result = LabL1SepOctPositiveCollector.collect(
      request, draw, sorted, 87000, 87000,
      { page -> drawReads.add(page); File(root, "draw-" + page + ".txt").readText() },
      { page -> sortedReads.add(page); File(root, "sorted-" + page + ".txt").readText() })
    assertEquals(listOf(1), drawReads)
    assertEquals(listOf(43500, 21750, 10875, 5437, 2718, 4077, 3397, 3057,
      2887, 2802, 2844, 2865, 2854, 2849, 2851, 2850), sortedReads)
    assertEquals("EK00003000", result.candidate)
    assertEquals(1, result.drawPage)
    assertEquals(2850, result.sortedPage)
    assertEquals(16, result.sortedPagesRead)
    assertEquals(50, result.drawTokens.size)
    assertEquals(50, result.sortedTokens.size)
    assertTrue(result.candidate in result.drawTokens)
    assertTrue(result.candidate in result.sortedTokens)
    assertEquals(draw, result.drawSource)
    assertEquals(sorted, result.sortedSource)
  }

  @Test fun crossRoleWrongPinAndWrongPageCountRejectedBeforeReader() {
    fun forbidden(page: Int): String = error("unexpected read " + page)
    for ((d, s, pages) in listOf(
      Triple(sorted, draw, 87000), Triple(draw.copy(sha256 = sorted.sha256), sorted, 87000),
      Triple(draw, sorted, 77000)
    )) {
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctPositiveCollector.collect(request, d, s, pages, pages,
          ::forbidden, ::forbidden)
      }
    }
    // Existing old-period API still refuses 87000, before any reader.
    assertThrows(IllegalStateException::class.java) {
      LabL1MayJuneSortedSearch.find(request.candidate, 87000, ::forbidden)
    }
  }

  @Test fun drawMissStopsBeforeSortedAndPartialOrDescendingSortedCannotPass() {
    val drawText = (2990..3039).joinToString("\n") {
      "EK" + it.toString().padStart(8, '0')
    }
    val miss = assertThrows(IllegalStateException::class.java) {
      LabL1SepOctPositiveCollector.collect(
        request.copy(candidate = "ZZ99999999"), draw, sorted, 87000, 87000,
        { drawText }, { error("sorted should not read after draw miss") })
    }
    assertEquals("L1_SEP_OCT_POSITIVE_MISS_HOLD", miss.message)
    for (bad in listOf("EK00003000", drawText.lines().reversed().joinToString("\n"))) {
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctPositiveCollector.collect(request, draw, sorted, 87000, 87000,
          { drawText }, { bad })
      }
    }
  }
}
