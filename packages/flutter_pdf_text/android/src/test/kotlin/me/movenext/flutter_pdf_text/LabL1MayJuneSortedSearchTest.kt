package me.movenext.flutter_pdf_text

import org.junit.Assert.*
import org.junit.Test

class LabL1MayJuneSortedSearchTest {
  private val count = LabL1MayJuneOwnerAttestedBytePair.expectedPageCount
  private fun token(n: Int) = "AB" + n.toString().padStart(8, '0')
  private fun page(n: Int) = (0 until 50).map { token((n - 1) * 50 + it) }
  private fun rejects(block: () -> Unit) {
    try {
      block()
      fail("Expected HOLD")
    } catch (_: IllegalStateException) {
      // Expected fail-closed outcome.
    }
  }

  @Test fun explicitCommandDoesNotCaptureOtherOperations() {
    assertEquals("AB00000001",
      LabL1MayJuneSortedSearch.requestedCandidate("LAB_MAY_JUNE_SORTED_SEARCH:AB00000001"))
    assertNull(LabL1MayJuneSortedSearch.requestedCandidate("AB00000001"))
    assertNull(LabL1MayJuneSortedSearch.requestedCandidate("LAB_MAY_JUNE_DRAW_PAGE:1"))
    for (bad in listOf("LAB_MAY_JUNE_SORTED_SEARCH", "LAB_MAY_JUNE_SORTED_SEARCH:ab00000001",
        "LAB_MAY_JUNE_SORTED_SEARCH:AB0000001", "LAB_MAY_JUNE_SORTED_SEARCH:AB00000001x")) {
      rejects { LabL1MayJuneSortedSearch.requestedCandidate(bad) }
    }
  }

  @Test fun firstMiddleAndLastPageMatchWithinReadBudget() {
    for (target in listOf(1, 38500, count)) {
      var reads = 0
      val candidate = page(target).last()
      val result = LabL1MayJuneSortedSearch.find(candidate, count) {
        reads++
        page(it).joinToString("\n")
      }
      assertEquals(target, result?.page)
      assertEquals(page(target), result?.tokens)
      assertTrue(reads in 1..LabL1MayJuneSortedSearch.maxPagesRead)
    }
  }

  @Test fun sampledMissReturnsNoPositiveEvidence() {
    var reads = 0
    assertNull(LabL1MayJuneSortedSearch.find("ZZ99999999", count) {
      reads++
      page(it).joinToString("\n")
    })
    assertTrue(reads in 1..LabL1MayJuneSortedSearch.maxPagesRead)
  }

  @Test fun malformedIdentityAndIncompleteOrUnorderedPageHold() {
    rejects { LabL1MayJuneSortedSearch.find("AB00000001", count - 1) { error("must not read") } }
    rejects { LabL1MayJuneSortedSearch.find("bad", count) { error("must not read") } }
    for (text in listOf(page(1).dropLast(1).joinToString("\n"),
        List(50) { token(0) }.joinToString("\n"),
        page(1).reversed().joinToString("\n"),
        "x".repeat(LabL1MayJuneDrawPage.maxTextChars + 1))) {
      rejects { LabL1MayJuneSortedSearch.find("AB00000001", count) { text } }
    }
  }
}
