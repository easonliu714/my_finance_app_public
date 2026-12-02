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

  @Test fun evidenceTokensAreDetachedAndReadOnly() {
    val tokens = page(1).toMutableList()
    val probe = api.collectDraw(source(draw), count, tokens.first(), 1) {
      tokens.joinToString("\n")
    }!!.copy(pageTokens = tokens)
    val frozen = api.immutableEvidence(probe)
    assertEquals(probe, frozen)
    tokens.clear()
    assertEquals(page(1), frozen.pageTokens)
    try {
      (frozen.pageTokens as MutableList<String>).clear()
      fail("Evidence must be read-only")
    } catch (_: UnsupportedOperationException) { }
    assertEquals(page(1), frozen.pageTokens)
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

  // This manifest is synthetic admission-test metadata only. It deliberately
  // does not claim that CI opened or authenticated the actual Owner PDFs.
  private fun admissionFixturePair(): LabL1MayJuneOwnerAttestedBytePair.VerifiedPair {
    val s = source(sorted)
    val d = source(draw)
    return LabL1MayJuneOwnerAttestedBytePair.VerifiedPair.fromVerifiedManifest(
      LabL1MayJuneOwnerAttestedBytePair.Manifest(
        s.period, s.tier, s.bytes, s.sha256, d.bytes, d.sha256))
  }

  @Test fun admittedPositivePublishesBothDetachedRoleProbesExactlyOnce() {
    val candidate = token(1)
    val d = api.collectDraw(source(draw), count, candidate, 1) {
      page(1).reversed().joinToString("\n")
    }!!
    val s = api.collectSorted(source(sorted), count, candidate) {
      page(it).joinToString("\n")
    }!!
    var calls = 0
    val outcome = api.admitCollectedEvidence(admissionFixturePair(), d, s) { a, b ->
      calls++
      assertEquals(d, a)
      assertEquals(s, b)
      assertNotSame(d, a)
      assertNotSame(s, b)
      assertEquals(draw, a.source.role)
      assertEquals(sorted, b.source.role)
      for (probe in listOf(a, b)) {
        try {
          (probe.pageTokens as MutableList<String>).clear()
          fail("Published evidence must be read-only")
        } catch (_: UnsupportedOperationException) { }
        assertEquals(50, probe.pageTokens.size)
      }
    }
    assertTrue(outcome is LabL1MayJuneDualPdfOracle.Outcome.PositiveCandidate)
    assertEquals(1, calls)
  }

  @Test fun gateHoldNeverPublishesEitherRoleEvidence() {
    val candidate = token(1)
    val d = api.collectDraw(source(draw), count, candidate, 1) {
      page(1).joinToString("\n")
    }!!
    val s = api.collectSorted(source(sorted), count, candidate) {
      page(it).joinToString("\n")
    }!!
    val invalid = listOf(
      d.copy(pageTokens = listOf(candidate)) to s,
      d to s.copy(candidate = token(2), returnedToken = token(2)),
      d to s.copy(pageTokens = s.pageTokens.reversed()),
      d.copy(source = d.source.copy(sha256 = "a".repeat(64))) to s,
      s to d,
      d to s.copy(matched = false, matchedPage = null, returnedToken = null,
        pageTokens = emptyList()),
      d.copy(pagesRead = 2) to s,
      d to s.copy(pagesRead = LabL1MayJuneSortedSearch.maxPagesRead + 1)
    )
    var calls = 0
    for ((a, b) in invalid) {
      val outcome = api.admitCollectedEvidence(admissionFixturePair(), a, b) { _, _ ->
        calls++
      }
      assertTrue(outcome is LabL1MayJuneDualPdfOracle.Outcome.Hold)
    }
    assertEquals(0, calls)
  }

}
