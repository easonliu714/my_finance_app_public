package me.movenext.flutter_pdf_text

import java.io.File
import org.junit.Assert.*
import org.junit.Test

class LabL1SepOctWorkerWiringTest {
  private val req = LabL1SepOctDualDispatch.Request("EK00003000", 1)
  private val id = "4242"
  private val wire = LabL1SepOctDualDispatch
  private val identity = LabL1PeriodSourceIdentity
  private val draw = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val sorted = identity.requireSepOctPinned(identity.sepOctPeriod,
    identity.cloud500Tier, LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val tokens = (2990..3039).map { "EK" + it.toString().padStart(8, '0') }

  private fun fixture(action: (File, File, File, File, File) -> Unit) {
    val root = java.nio.file.Files.createTempDirectory("lab-sep-oct-worker").toFile()
    try {
      val files = File(root, "files").apply { mkdir() }
      val cache = File(root, "cache").apply { mkdir() }
      val lab = File(files, "issue13_cloud500_diag").apply { mkdir() }
      val marker = File(lab, "l1-native-inflight.json").apply {
        writeText(wire.expectedMarker(req, id))
      }
      val result = File(lab, "platform_probe_" + id + ".json")
      action(files, cache, marker, result, root)
    } finally { root.deleteRecursively() }
  }

  // Synthetic positive only exercises the post-session publication boundary.
  private fun positive() = LabL1SepOctPositiveCollector.combine(req,
    LabL1SepOctPositiveCollector.DrawEvidence(req, draw, 87000, tokens.reversed()),
    LabL1SepOctPositiveCollector.SortedEvidence(req, sorted, 87000, 2850, 16, tokens))

  @Test fun reservedPrefixAndExactChannelWorkerAdmission() {
    assertEquals(req, wire.parse("LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:1"))
    assertNull(wire.parse("LAB_MAY_JUNE_DUAL_POSITIVE:EK00003000:1"))
    for (bad in listOf("LAB_SEP_OCT", "LAB_SEP_OCT_DUAL_POSITIVE",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:0",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:87001",
      "LAB_SEP_OCT_DUAL_POSITIVE:ek00003000:1",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:01",
      "LAB_SEP_OCT_DUAL_POSITIVE:EK00003000:1:EXTRA")) {
      assertThrows(IllegalStateException::class.java) { wire.parse(bad) }
    }
    fixture { files, cache, marker, result, _ ->
      val d = File(files, "draw.pdf").apply { writeText("draw") }
      val s = File(cache, "sorted.pdf").apply { writeText("sorted") }
      assertEquals(result, wire.admit(files, cache, d.path, s.path,
        result.path, id, req))
      assertFalse(result.exists())
      assertThrows(IllegalStateException::class.java) {
        wire.admit(files, cache, d.path, d.path, result.path, id, req)
      }
      marker.writeText(wire.expectedMarker(req, id).replace("115-09-10", "115-05-06"))
      assertThrows(IllegalStateException::class.java) {
        wire.admit(files, cache, d.path, s.path, result.path, id, req)
      }
      marker.writeText(wire.expectedMarker(req, id))
      result.writeText("PREEXISTING")
      assertThrows(IllegalStateException::class.java) {
        wire.admit(files, cache, d.path, s.path, result.path, id, req)
      }
      assertEquals("PREEXISTING", result.readText())
    }
  }

  @Test fun readyTerminalOnlyAfterLeaseFinishAndRawCanonicalPublication() {
    fixture { files, _, marker, result, _ ->
      val lease = LabL1NativeProbeLease()
      val custody = LabL1NativeResultCustody()
      assertTrue(lease.tryAcquire())
      lease.noteStart(7)
      assertTrue(custody.publish(result.path, "running", "{\"status\":\"running\"}"))
      val terminal = wire.terminalAfterCleanup(files, result, id, req, positive(), lease, custody)
      assertThrows(IllegalStateException::class.java) { terminal() }
      assertEquals("{\"status\":\"running\"}", result.readText())
      var stopped = false
      lease.finish({ start -> assertEquals(7, start); stopped = true }) {
        assertTrue(stopped)
        assertFalse(lease.isActive())
        terminal()
      }
      assertEquals(wire.encodeClosedReceipt(req, id, 2850, 16,
        tokens.reversed(), tokens), result.readText())
      assertFalse(custody.publish(result.path, "running", "LATE"))
      assertEquals(wire.expectedMarker(req, id), marker.readText())
    }
  }

  @Test fun markerDriftAndStopFailureCannotPublishComplete() {
    fixture { files, _, marker, result, _ ->
      val lease = LabL1NativeProbeLease()
      assertTrue(lease.tryAcquire())
      val custody = LabL1NativeResultCustody()
      val terminal = wire.terminalAfterCleanup(files, result, id, req, positive(), lease, custody)
      marker.writeText(wire.expectedMarker(req, id).replace(id, "999"))
      assertThrows(IllegalStateException::class.java) {
        lease.finish({}) { terminal() }
      }
      assertFalse(result.exists())
      assertTrue(lease.tryAcquire())
      marker.writeText(wire.expectedMarker(req, id))
      val next = wire.terminalAfterCleanup(files, result, id, req, positive(), lease, custody)
      assertThrows(IllegalStateException::class.java) {
        lease.finish({ throw IllegalStateException("stop failed") }) { next() }
      }
      assertFalse(result.exists())
    }
  }
}
