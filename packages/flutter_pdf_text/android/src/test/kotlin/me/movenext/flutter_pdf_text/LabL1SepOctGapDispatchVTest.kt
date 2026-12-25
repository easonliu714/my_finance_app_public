package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class LabL1SepOctGapDispatchVTest {
  private val wire=LabL1SepOctGapDispatch
  private val candidate="EJ00000471"
  private val rid="222222222222222222222222"
  private val id=LabL1PeriodSourceIdentity
  private val sorted=id.requireSepOctPinned(id.sepOctPeriod,id.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val draw=id.requireSepOctPinned(id.sepOctPeriod,id.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val tokens=((440..470)+(2358..2376)).map{"EJ"+it.toString().padStart(8,'0')}
  private val gap=LabL1SepOctSortedGapSearch.Gap(candidate,sorted,1,16,"EJ00000470","EJ00002358",tokens)

  private fun fixture(action:(File,File,File,File)->Unit) {
    val root=Files.createTempDirectory("v-v7-wire").toFile()
    try {
      val files=File(root,"files").apply{mkdir()}
      val cache=File(root,"cache").apply{mkdir()}
      val lab=File(files,"issue13_cloud500_diag").apply{mkdir()}
      val marker=File(lab,"l1-native-inflight.json").apply{writeText(wire.expectedMarker(candidate,rid))}
      val result=File(lab,"platform_probe_$rid.json")
      action(files,cache,marker,result)
    } finally {root.deleteRecursively()}
  }

  @Test fun actualHostWitnessSerializesExactSortedOnlyRoleAndNoGlobalVerdict() {
    val path=System.getenv("LAB_C500_NEGATIVE_FIXTURE_DIR")
    assumeTrue(path!=null)
    val root=File(path!!)
    val actual=LabL1SepOctSortedGapSearch.find(candidate,87000,sorted){p->File(root,"sorted-$p.txt").readText()}
    val marker=wire.expectedMarker(candidate,rid)
    val raw=wire.encodeClosedReceipt(candidate,rid,actual)
    assertTrue(marker.toByteArray().size<=512)
    assertTrue(raw.startsWith(marker.trimEnd().dropLast(1)+","))
    assertTrue(raw.contains("\"authority\":\"LAB_BOUNDED_INTERIOR_GAP_ONLY\""))
    assertTrue(raw.contains("\"global_not_win\":\"HOLD\""))
    assertTrue(raw.contains("\"sorted_page\":1,\"sorted_pages_read\":16"))
    assertTrue(raw.contains("\"lower_token\":\"EJ00000470\",\"upper_token\":\"EJ00002358\""))
    assertFalse(raw.contains("\"draw_"))
    assertTrue(raw.endsWith("}\n"))
  }

  @Test fun forgedWitnessNonAdjacentAndRolesFailEncoder() {
    for(bad in listOf(gap.copy(source=draw),gap.copy(page=0),gap.copy(page=87001),gap.copy(reads=18),
      gap.copy(lower="EJ00000469"),gap.copy(upper="EJ00002359"),
      gap.copy(tokens=tokens.reversed()),gap.copy(tokens=tokens.dropLast(1)+tokens.first()),
      gap.copy(candidate="EJ00000472"))) {
      assertThrows(IllegalArgumentException::class.java){wire.encodeClosedReceipt(candidate,rid,bad)}
    }
  }

  @Test fun markerDriftStopFailureAndPriorFailureCannotPublishComplete() {
    fixture{files,_,marker,result->
      val lease=LabL1NativeProbeLease()
      val custody=LabL1NativeResultCustody()
      assertTrue(lease.tryAcquire())
      val staged=wire.terminalAfterCleanup(files,result,rid,candidate,gap,lease,custody)
      marker.writeText(wire.expectedMarker(candidate,rid).replace("115-09-10","115-05-06"))
      assertThrows(IllegalStateException::class.java){lease.finish({}){staged()}}
      assertFalse(result.exists())
      marker.writeText(wire.expectedMarker(candidate,rid))
      assertTrue(lease.tryAcquire())
      val next=wire.terminalAfterCleanup(files,result,rid,candidate,gap,lease,custody)
      assertThrows(IllegalStateException::class.java){lease.finish({throw IllegalStateException("stop")}){next()}}
      assertFalse(result.exists())
      assertTrue(lease.tryAcquire())
      val last=wire.terminalAfterCleanup(files,result,rid,candidate,gap,lease,custody)
      assertTrue(custody.publish(result.path,"failure","FAIL"))
      assertThrows(IllegalStateException::class.java){lease.finish({}){last()}}
      assertEquals("FAIL",result.readText())
    }
  }

  @Test fun legacyMarkerAndUnsafePathCannotAdmitV7() {
    fixture{files,cache,marker,result->
      val source=File(cache,"sorted.pdf").apply{writeText("fixture")}
      marker.writeText(LabL1SepOctDualDispatch.expectedMarker(LabL1SepOctDualDispatch.Request("EK00003000",1),rid))
      assertThrows(IllegalStateException::class.java){wire.admit(files,cache,source.path,result.path,rid,candidate)}
      assertFalse(result.exists())
      marker.writeText(wire.expectedMarker(candidate,rid))
      val external=File(files.parentFile,"outside.pdf").apply{writeText("outside")}
      assertThrows(IllegalStateException::class.java){wire.admit(files,cache,external.path,result.path,rid,candidate)}
      assertThrows(IllegalStateException::class.java){wire.admit(files,cache,source.path,File(cache,result.name).path,rid,candidate)}
      val sentinel=File(result.parentFile,"sentinel").apply{writeText("KEEP")}
      Files.createSymbolicLink(result.toPath(),sentinel.toPath())
      assertThrows(IllegalStateException::class.java){wire.admit(files,cache,source.path,result.path,rid,candidate)}
      assertEquals("KEEP",sentinel.readText())
      assertTrue(Files.isSymbolicLink(result.toPath()))
    }
  }
}
