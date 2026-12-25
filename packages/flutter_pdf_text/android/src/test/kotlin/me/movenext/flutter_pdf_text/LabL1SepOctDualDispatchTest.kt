package me.movenext.flutter_pdf_text

import java.io.File
import org.junit.Assert.*
import org.junit.Test

class LabL1SepOctDualDispatchTest {
  private val request = LabL1SepOctDualDispatch.Request("EK00003000", 1)
  private val id = "123456789012345678901234"
  // Synthetic wire golden, not native renderer evidence.
  private val markerGolden = """{"version":6,"operation":"sep_oct_dual_positive","period":"115-09-10","tier":"cloud-500","descriptor_version":"cloud500-source-v1","parser_version":"pdf-renderer-l1-v1","candidate":"EK00003000","draw_page":1,"request_id":"123456789012345678901234","draw_role":"DRAW_ORDER","draw_bytes":165808376,"draw_sha256":"fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1","sorted_role":"SORTED","sorted_bytes":135200171,"sorted_sha256":"bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005","page_count":87000}""" + "\n"
  private val receiptGolden = """{"version":6,"operation":"sep_oct_dual_positive","period":"115-09-10","tier":"cloud-500","descriptor_version":"cloud500-source-v1","parser_version":"pdf-renderer-l1-v1","candidate":"EK00003000","draw_page":1,"request_id":"123456789012345678901234","draw_role":"DRAW_ORDER","draw_bytes":165808376,"draw_sha256":"fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1","sorted_role":"SORTED","sorted_bytes":135200171,"sorted_sha256":"bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005","page_count":87000,"status":"complete","stage":"L1_SEP_OCT_DUAL_POSITIVE_COMPLETE","authority":"LAB_DIAGNOSTIC_ONLY","global_not_win":"HOLD","renderer_closed":true,"lease_released":true,"draw_pages_read":1,"sorted_page":2850,"sorted_pages_read":17,"draw_extraction_complete":true,"sorted_extraction_complete":true,"draw_tokens":["EK00003039","EK00003038","EK00003037","EK00003036","EK00003035","EK00003034","EK00003033","EK00003032","EK00003031","EK00003030","EK00003029","EK00003028","EK00003027","EK00003026","EK00003025","EK00003024","EK00003023","EK00003022","EK00003021","EK00003020","EK00003019","EK00003018","EK00003017","EK00003016","EK00003015","EK00003014","EK00003013","EK00003012","EK00003011","EK00003010","EK00003009","EK00003008","EK00003007","EK00003006","EK00003005","EK00003004","EK00003003","EK00003002","EK00003001","EK00003000","EK00002999","EK00002998","EK00002997","EK00002996","EK00002995","EK00002994","EK00002993","EK00002992","EK00002991","EK00002990"],"sorted_tokens":["EK00002990","EK00002991","EK00002992","EK00002993","EK00002994","EK00002995","EK00002996","EK00002997","EK00002998","EK00002999","EK00003000","EK00003001","EK00003002","EK00003003","EK00003004","EK00003005","EK00003006","EK00003007","EK00003008","EK00003009","EK00003010","EK00003011","EK00003012","EK00003013","EK00003014","EK00003015","EK00003016","EK00003017","EK00003018","EK00003019","EK00003020","EK00003021","EK00003022","EK00003023","EK00003024","EK00003025","EK00003026","EK00003027","EK00003028","EK00003029","EK00003030","EK00003031","EK00003032","EK00003033","EK00003034","EK00003035","EK00003036","EK00003037","EK00003038","EK00003039"]}""" + "\n"
  private val tokens = (2990..3039).map { "EK" + it.toString().padStart(8, '0') }

  @Test fun markerIsByteExactAndUsesGlobalPath() {
    val root = java.nio.file.Files.createTempDirectory("lab-v6-wire").toFile()
    try {
      val lab = File(root, "issue13_cloud500_diag").apply { mkdir() }
      val marker = File(lab, "l1-native-inflight.json")
      assertEquals(markerGolden, LabL1SepOctDualDispatch.expectedMarker(request, id))
      marker.writeText(markerGolden)
      LabL1SepOctDualDispatch.requireMarker(root, request, id)
      for (bad in listOf(
        markerGolden.replace("\"version\":6", "\"version\":5"),
        markerGolden.replace("115-09-10", "115-05-06"),
        markerGolden.replace("\"draw_role\":\"DRAW_ORDER\"", "\"draw_role\":\"SORTED\""),
        markerGolden.replace(id, "2"),
        markerGolden.replace("\"version\":6", "\"version\":6,\"version\":6"),
        markerGolden.trim()
      )) {
        marker.writeText(bad)
        assertThrows(IllegalStateException::class.java) {
          LabL1SepOctDualDispatch.requireMarker(root, request, id)
        }
        assertEquals(bad, marker.readText())
      }
    } finally { root.deleteRecursively() }
  }

  @Test fun closedSyntheticPositiveWireMatchesDartGoldenAndRejectsMiss() {
    assertEquals(receiptGolden, LabL1SepOctDualDispatch.encodeClosedReceipt(
      request, id, 2850, 17, tokens.reversed(), tokens))
    assertThrows(IllegalArgumentException::class.java) {
      LabL1SepOctDualDispatch.encodeClosedReceipt(
        request, id, 87001, 17, tokens.reversed(), tokens)
    }
    assertThrows(IllegalArgumentException::class.java) {
      LabL1SepOctDualDispatch.encodeClosedReceipt(
        request, id, 2850, 17, tokens.reversed(), tokens.reversed())
    }
    assertThrows(IllegalArgumentException::class.java) {
      LabL1SepOctDualDispatch.encodeClosedReceipt(
        request, id, 2850, 17, tokens.map { "AB" + it.substring(2) }, tokens)
    }
  }
}
