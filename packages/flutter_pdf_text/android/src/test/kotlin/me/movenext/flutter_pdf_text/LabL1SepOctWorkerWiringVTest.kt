package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Test

class LabL1SepOctWorkerWiringVTest {
  private val wire = LabL1SepOctDualDispatch
  private val request = LabL1SepOctDualDispatch.Request("EK00003000",87000)
  private val id = "987654321"
  private val identity = LabL1PeriodSourceIdentity
  private val d = identity.requireSepOctPinned(identity.sepOctPeriod,identity.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val s = identity.requireSepOctPinned(identity.sepOctPeriod,identity.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val tokens = (2990..3039).map { "EK" + it.toString().padStart(8,'0') }

  private fun positive() = LabL1SepOctPositiveCollector.combine(request,
    LabL1SepOctPositiveCollector.DrawEvidence(request,d,87000,tokens.reversed()),
    LabL1SepOctPositiveCollector.SortedEvidence(request,s,87000,1,1,tokens))

  private fun fixture(block: (File,File,File,File) -> Unit) {
    val root = Files.createTempDirectory("v-sepoct-worker").toFile()
    try {
      val files = File(root,"files").apply { mkdir() }
      val cache = File(root,"cache").apply { mkdir() }
      val lab = File(files,"issue13_cloud500_diag").apply { mkdir() }
      val marker = File(lab,"l1-native-inflight.json").apply { writeText(wire.expectedMarker(request,id)) }
      val result = File(lab,"platform_probe_$id.json")
      block(files,cache,marker,result)
    } finally { root.deleteRecursively() }
  }

  @Test fun malformedReservedPrefixNeverDispatchesAndMaxPageAccepted() {
    assertEquals(request,wire.parse("LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:87000"))
    for (bad in listOf(
      "LAB_SEP_OCT_OTHER:EK00003000:1",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:00001",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:1\n",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:100000",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK0000300:1"
    )) assertThrows(IllegalStateException::class.java) { wire.parse(bad) }
    assertNull(wire.parse("LAB_L1_EXPORT:1"))
  }

  @Test fun terminalCannotStageInactiveOrMismatchedEvidence() {
    fixture { files,_,marker,result ->
      val l = LabL1NativeProbeLease()
      val c = LabL1NativeResultCustody()
      assertThrows(IllegalStateException::class.java) {
        wire.terminalAfterCleanup(files,result,id,request,positive(),l,c)
      }
      assertTrue(l.tryAcquire())
      for (bad in listOf(positive().copy(candidate="EK00003001"),positive().copy(drawPage=1),
                          positive().copy(drawSource=s),positive().copy(sortedSource=d))) {
        assertThrows(IllegalStateException::class.java) {
          wire.terminalAfterCleanup(files,result,id,request,bad,l,c)
        }
      }
      assertFalse(result.exists())
      assertEquals(wire.expectedMarker(request,id),marker.readText())
      l.finish({}) {}
    }
  }

  @Test fun terminalAlreadyFailureCannotBeOverwrittenAndLateReplayDenied() {
    fixture { files,_,marker,result ->
      val l = LabL1NativeProbeLease()
      val c = LabL1NativeResultCustody()
      assertTrue(l.tryAcquire())
      val terminal = wire.terminalAfterCleanup(files,result,id,request,positive(),l,c)
      assertTrue(c.publish(result.path,"failure","FAILURE"))
      assertThrows(IllegalStateException::class.java) {
        l.finish({}) { terminal() }
      }
      assertEquals("FAILURE",result.readText())
      assertFalse(c.publish(result.path,"running","LATE"))
      assertThrows(IllegalStateException::class.java) { terminal() }
      assertEquals(wire.expectedMarker(request,id),marker.readText())
    }
  }

  @Test fun exactNewReceiptPathRejectsAliasLinkAndEscapedResult() {
    fixture { files,cache,marker,result ->
      val draw = File(files,"d.pdf").apply { writeText("draw") }
      val sorted = File(cache,"s.pdf").apply { writeText("sorted") }
      val escaped = File(cache,result.name)
      assertThrows(IllegalStateException::class.java) {
        wire.admit(files,cache,draw.path,sorted.path,escaped.path,id,request)
      }
      assertFalse(escaped.exists())
      val hard = File(cache,"same-inode.pdf")
      Files.createLink(hard.toPath(),draw.toPath())
      assertThrows(IllegalStateException::class.java) {
        wire.admit(files,cache,draw.path,hard.path,result.path,id,request)
      }
      val sentinel = File(result.parentFile,"sentinel").apply { writeText("KEEP") }
      Files.createSymbolicLink(result.toPath(),sentinel.toPath())
      assertThrows(IllegalStateException::class.java) {
        wire.admit(files,cache,draw.path,sorted.path,result.path,id,request)
      }
      assertEquals("KEEP",sentinel.readText())
      assertTrue(Files.isSymbolicLink(result.toPath()))
      assertEquals(wire.expectedMarker(request,id),marker.readText())
    }
  }
}
