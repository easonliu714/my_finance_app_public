package me.movenext.flutter_pdf_text

import org.junit.Assert.*
import org.junit.Test

/** Synthetic text only; no real PDF, renderer or native custody claim. */
class LabL1MayJunePlatformPositiveSessionTest {
  private val api = LabL1MayJunePlatformPositiveSession
  private val oracle = LabL1MayJuneDualPdfOracle
  private val count = LabL1MayJuneOwnerAttestedBytePair.expectedPageCount
  private val draw = LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER
  private val sorted = LabL1MayJuneDualPdfOracle.Role.SORTED

  private fun source(role: LabL1MayJuneDualPdfOracle.Role): LabL1MayJuneDualPdfOracle.Source {
    val pin = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(role)
    return LabL1MayJuneDualPdfOracle.Source(
      LabL1PeriodSourceIdentity.mayJunePeriod, LabL1PeriodSourceIdentity.cloud500Tier,
      role, if (role == draw) oracle.drawOrderUri else oracle.sortedUri,
      pin.first, pin.second, LabL1PeriodSourceIdentity.parserVersion)
  }

  private fun token(n: Int) = "AB" + n.toString().padStart(8, '0')
  private fun page(n: Int) = (0 until 50).map { token((n - 1) * 50 + it) }
  private fun hold(block: () -> Unit) {
    try { block(); fail("Expected HOLD") } catch (_: IllegalStateException) { }
  }

  @Test fun drawCollectorReadsOnlySelectedPageAndRetainsOrder() {
    val target = count
    val expected = page(target).reversed()
    var reads = 0
    val result = api.collectDraw(source(draw), count, expected.first(), target) {
      assertEquals(target, it)
      reads++
      expected.joinToString("\n")
    }
    assertEquals(1, reads)
    assertEquals(1, result?.pagesRead)
    assertEquals(target, result?.matchedPage)
    assertEquals(expected, result?.pageTokens)
  }

  @Test fun sortedCollectorRecordsActualBoundedReadsAndCandidate() {
    for (target in listOf(1, 38500, count)) {
      var reads = 0
      val candidate = page(target).last()
      val result = api.collectSorted(source(sorted), count, candidate) {
        reads++
        page(it).joinToString("\n")
      }
      assertEquals(target, result?.matchedPage)
      assertEquals(candidate, result?.returnedToken)
      assertEquals(reads, result?.pagesRead)
      assertTrue(reads in 1..LabL1MayJuneSortedSearch.maxPagesRead)
    }
  }

  @Test fun roleDigestPageCountAndRequestDriftRejectBeforeRead() {
    val neverRead: (Int) -> String = { error("read must not occur") }
    hold { api.collectDraw(source(sorted), count, token(1), 1, neverRead) }
    hold { api.collectDraw(source(draw).copy(sha256 = "a".repeat(64)),
      count, token(1), 1, neverRead) }
    hold { api.collectSorted(source(draw), count, token(1), neverRead) }
    hold { api.collectSorted(source(sorted), count - 1, token(1), neverRead) }
    hold { api.collectDraw(source(draw), count, "bad", 1, neverRead) }
    hold { api.collectDraw(source(draw), count, token(1), 0, neverRead) }
  }

  @Test fun partialPageOrSampledMissCannotCreatePositiveProbe() {
    hold { api.collectDraw(source(draw), count, token(1), 1) {
      page(1).dropLast(1).joinToString("\n")
    } }
    assertNull(api.collectDraw(source(draw), count, "ZZ99999999", 1) {
      page(it).joinToString("\n")
    })
    assertNull(api.collectSorted(source(sorted), count, "ZZ99999999") {
      page(it).joinToString("\n")
    })
    hold { api.collectSorted(source(sorted), count, token(1)) {
      page(it).reversed().joinToString("\n")
    } }
  }
}
