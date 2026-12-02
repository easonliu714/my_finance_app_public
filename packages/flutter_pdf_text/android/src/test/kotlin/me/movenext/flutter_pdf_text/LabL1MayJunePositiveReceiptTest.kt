package me.movenext.flutter_pdf_text

import org.junit.Assert.*
import org.junit.Test

/** Synthetic contract fixtures only, not authenticated PDF or worker-exit proof. */
class LabL1MayJunePositiveReceiptTest {
  private val oracle = LabL1MayJuneDualPdfOracle
  private val api = LabL1MayJunePositiveReceipt
  private val candidate = "AA00000000"
  private val request = "123456789012345678901234"
  private val count = LabL1MayJuneOwnerAttestedBytePair.expectedPageCount
  private val tokens = (0 until 50).map { "AA" + it.toString().padStart(8, '0') }
  private val drawRole = LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER
  private val sortedRole = LabL1MayJuneDualPdfOracle.Role.SORTED
  private fun probe(role: LabL1MayJuneDualPdfOracle.Role): LabL1MayJuneDualPdfOracle.Probe {
    val pin = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(role)
    val src = LabL1MayJuneDualPdfOracle.Source(
      LabL1PeriodSourceIdentity.mayJunePeriod, LabL1PeriodSourceIdentity.cloud500Tier,
      role, if (role == drawRole) oracle.drawOrderUri else oracle.sortedUri,
      pin.first, pin.second, LabL1PeriodSourceIdentity.parserVersion)
    return LabL1MayJuneDualPdfOracle.Probe(src, candidate, true, count, candidate,
      if (role == drawRole) tokens.reversed() else tokens, count,
      if (role == drawRole) 1 else 17, true)
  }
  private val draw = probe(drawRole)
  private val sorted = probe(sortedRole)
  private val outcome = LabL1MayJuneDualPdfOracle.Outcome.PositiveCandidate(candidate, count, count)

  private fun rejects(block: () -> Unit) {
    try { block(); fail("Expected receipt HOLD") }
    catch (_: IllegalArgumentException) { }
    catch (_: IllegalStateException) { }
  }

  @Test fun completeV5SchemaPreservesRolesAndFitsByteBudget() {
    val actual = api.encode(request, candidate, count, outcome, draw, sorted)
    val d = draw.pageTokens.joinToString(",", "[", "]") { "\"$it\"" }
    val s = sorted.pageTokens.joinToString(",", "[", "]") { "\"$it\"" }
    val drawSha = draw.source.sha256
    val sortedSha = sorted.source.sha256
    val expected = """{"request_id":"$request","candidate":"$candidate","draw_page":$count,"draw_sha256":"$drawSha","sorted_sha256":"$sortedSha","status":"complete","stage":"L1_OWNER_DUAL_POSITIVE_COMPLETE","authority":"LAB_DIAGNOSTIC_ONLY","global_not_win":"HOLD","page_count":$count,"draw_pages_read":1,"sorted_page":$count,"sorted_pages_read":17,"draw_extraction_complete":true,"sorted_extraction_complete":true,"draw_tokens":$d,"sorted_tokens":$s}"""
    assertEquals(expected, actual)
    assertTrue(actual.toByteArray(Charsets.UTF_8).size <= api.maxBytes)
    assertEquals(actual, api.encode(request, candidate, count, outcome, draw, sorted))
  }

  @Test fun invalidRequestOutcomeOrPageCannotStageComplete() {
    for (id in listOf("", "../x", "9".repeat(25), "123\n")) {
      rejects { api.encode(id, candidate, count, outcome, draw, sorted) }
    }
    rejects { api.encode(request, candidate, count - 1, outcome, draw, sorted) }
    rejects { api.encode(request, "AA00000001", count, outcome, draw, sorted) }
    rejects { api.encode(request, candidate, count,
      LabL1MayJuneDualPdfOracle.Outcome.Hold("synthetic"), draw, sorted) }
    rejects { api.encode(request, candidate, count,
      outcome.copy(authority = "PRODUCTION"), draw, sorted) }
  }

  @Test fun malformedEvidenceNeverSerializesAsComplete() {
    val bad = listOf(
      draw.copy(pageTokens = tokens.dropLast(1)) to sorted,
      draw to sorted.copy(pageTokens = tokens.reversed()),
      draw.copy(source = draw.source.copy(sha256 = "a".repeat(64))) to sorted,
      sorted to draw,
      draw.copy(pagesRead = 2) to sorted,
      draw to sorted.copy(pagesRead = 18),
      draw to sorted.copy(extractionComplete = false),
      draw to sorted.copy(returnedToken = "AA00000001")
    )
    for ((a, b) in bad) rejects {
      api.encode(request, candidate, count, outcome, a, b)
    }
  }
}
