package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Test

class LabL1SepOctSequentialSessionVTest {
  private val identity = LabL1PeriodSourceIdentity
  private val draw = identity.requireSepOctPinned(identity.sepOctPeriod, identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val sorted = identity.requireSepOctPinned(identity.sepOctPeriod, identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val request = LabL1SepOctDualDispatch.Request("EK00003000",1)
  private fun tokens() = (2990..3039).map { "EK" + it.toString().padStart(8,'0') }.toMutableList()

  @Test fun combinedResultNeverDependsOnMutableCallerTokenBuffers() {
    val d = tokens()
    val s = tokens()
    val result = LabL1SepOctPositiveCollector.combine(request,
      LabL1SepOctPositiveCollector.DrawEvidence(request,draw,87000,d),
      LabL1SepOctPositiveCollector.SortedEvidence(request,sorted,87000,2850,16,s))
    d.clear()
    s[0] = "ZZ99999999"
    assertEquals(50,result.drawTokens.size)
    assertEquals("EK00002990",result.sortedTokens.first())
    assertTrue(request.candidate in result.drawTokens)
    assertThrows(UnsupportedOperationException::class.java) {
      (result.drawTokens as MutableList<String>).clear()
    }
  }

  @Test fun eitherInvalidIdentityPreventsBothReadersAndRoleMissStopsSorted() {
    var calls = 0
    val good = tokens().joinToString("\n")
    for ((d,s) in listOf(draw.copy(pageCount=77000) to sorted, draw to sorted.copy(sha256=draw.sha256))) {
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctPositiveCollector.collect(request,d,s,87000,87000,{ calls++; good },{ calls++; good })
      }
      assertEquals(0,calls)
    }
    val noCandidate = (3100..3149).joinToString("\n") { "EK"+it.toString().padStart(8,'0') }
    assertThrows(IllegalStateException::class.java) {
      LabL1SepOctPositiveCollector.collect(request,draw,sorted,87000,87000,
        { calls++; noCandidate }, { fail("sorted opened after draw miss"); good })
    }
    assertEquals(1,calls)
  }

  @Test fun evidenceRejectsDuplicateFullPageAndCrossRequest() {
    val t = tokens()
    val d = LabL1SepOctPositiveCollector.DrawEvidence(request,draw,87000,t)
    val s = LabL1SepOctPositiveCollector.SortedEvidence(request,sorted,87000,2850,16,t)
    val duplicate = t.dropLast(1) + t.first()
    for (bad in listOf(d.copy(tokens=duplicate),d.copy(request=request.copy(candidate="EK00003001")),d.copy(source=sorted))) {
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctPositiveCollector.combine(request,bad,s)
      }
    }
    assertThrows(IllegalStateException::class.java) {
      LabL1SepOctPositiveCollector.combine(request,d,s.copy(tokens=duplicate))
    }
  }

  @Test fun privateAdmissionRefusesEscapedAncestorAndDirectoryWithoutOpeningRenderer() {
    val outer = Files.createTempDirectory("v-sepoct-native-path").toFile()
    try {
      val files = File(outer,"files").apply { mkdir() }
      val cache = File(outer,"cache").apply { mkdir() }
      val out = File(outer,"outside").apply { mkdir() }
      val drawFile = File(files,"draw.pdf").apply { writeText("draw") }
      File(out,"escape.pdf").writeText("outside")
      val symlink = File(cache,"outside-link")
      Files.createSymbolicLink(symlink.toPath(),out.toPath())
      val escaped = File(symlink,"escape.pdf")
      for (bad in listOf(escaped,cache,File(cache,"missing.pdf"))) {
        assertThrows(IllegalStateException::class.java) {
          LabL1SepOctPlatformPositiveSession.requireDistinctPrivateSources(drawFile,bad,files,cache)
        }
      }
      assertEquals("draw",drawFile.readText())
      assertEquals("outside",File(out,"escape.pdf").readText())
    } finally { outer.deleteRecursively() }
  }
}
