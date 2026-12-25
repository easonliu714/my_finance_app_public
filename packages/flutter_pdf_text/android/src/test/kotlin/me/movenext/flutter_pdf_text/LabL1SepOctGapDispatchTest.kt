package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Test

class LabL1SepOctGapDispatchTest {
  private val wire = LabL1SepOctGapDispatch
  private val candidate = "EJ00000471"
  private val id = "777777"
  private val identity = LabL1PeriodSourceIdentity
  private val sorted = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val tokens = ((440..470) + (2358..2376)).map {"EJ" + it.toString().padStart(8,'0')}
  private val gap = LabL1SepOctSortedGapSearch.Gap(candidate, sorted, 1,16,
    "EJ00000470","EJ00002358",tokens)

  @Test fun gapOnlyCommandAndStrictCanonicalReceipt() {
    assertEquals(candidate,wire.parse("LAB_SEP_OCT_SORTED_GAP:" + candidate))
    assertNull(wire.parse("LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:1"))
    assertThrows(IllegalStateException::class.java) { wire.parse("LAB_SEP_OCT_SORTED_GAP:BAD") }
    val raw = wire.encodeClosedReceipt(candidate,id,gap)
    assertTrue(raw.contains("\"global_not_win\":\"HOLD\""))
    assertTrue(raw.endsWith("\n"))
    assertThrows(IllegalArgumentException::class.java) {
      wire.encodeClosedReceipt(candidate,id,gap.copy(upper="EJ00002359"))
    }
  }

  @Test fun sameGlobalMarkerAndTerminalOnlyAfterLeaseRelease() {
    val root = Files.createTempDirectory("v7-gap-wire").toFile()
    try {
      val files = File(root,"files").apply{mkdir()}
      val cache = File(root,"cache").apply{mkdir()}
      val lab = File(files,"issue13_cloud500_diag").apply{mkdir()}
      val marker = File(lab,"l1-native-inflight.json").apply{writeText(wire.expectedMarker(candidate,id))}
      val result = File(lab,"platform_probe_" + id + ".json")
      val source = File(cache,"sorted.pdf").apply{writeText("synthetic")}
      assertEquals(result,wire.admit(files,cache,source.path,result.path,id,candidate))
      val lease = LabL1NativeProbeLease()
      assertTrue(lease.tryAcquire())
      val custody = LabL1NativeResultCustody()
      val terminal = wire.terminalAfterCleanup(files,result,id,candidate,gap,lease,custody)
      assertThrows(IllegalStateException::class.java){terminal()}
      assertFalse(result.exists())
      lease.finish({}){terminal()}
      assertEquals(wire.encodeClosedReceipt(candidate,id,gap),result.readText())
      assertEquals(wire.expectedMarker(candidate,id),marker.readText())
      assertFalse(custody.publish(result.path,"running","late"))
    } finally {root.deleteRecursively()}
  }
}
