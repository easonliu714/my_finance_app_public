package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Test

class LabL1SepOctDualDispatchVTest {
  private val candidate = "EK00003000"
  private val id = "987654321"
  private val request = LabL1SepOctDualDispatch.Request(candidate, 87000)
  private val tokens = (2990..3039).map { "EK" + it.toString().padStart(8, '0') }

  @Test fun independentlyCheckedMarkerBindsEveryRoleAndProtocolField() {
    val marker = LabL1SepOctDualDispatch.expectedMarker(request, id)
    assertTrue(marker.endsWith("}\n"))
    assertTrue(marker.length in 400..1024)
    val expected = listOf(
      "\"version\":6", "\"operation\":\"sep_oct_dual_positive\"",
      "\"period\":\"115-09-10\"", "\"tier\":\"cloud-500\"",
      "\"descriptor_version\":\"cloud500-source-v1\"", "\"parser_version\":\"pdf-renderer-l1-v1\"",
      "\"candidate\":\"EK00003000\"", "\"draw_page\":87000", "\"request_id\":\"987654321\"",
      "\"draw_role\":\"DRAW_ORDER\"", "\"draw_bytes\":165808376",
      "\"draw_sha256\":\"fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1\"",
      "\"sorted_role\":\"SORTED\"", "\"sorted_bytes\":135200171",
      "\"sorted_sha256\":\"bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005\"",
      "\"page_count\":87000"
    )
    assertEquals(expected.joinToString(",", "{", "}\n"), marker)
  }

  @Test fun malformedCommandsRejectAtBothMarkerAndReceiptEncoder() {
    val bad = listOf(
      LabL1SepOctDualDispatch.Request("ek00003000", 1),
      LabL1SepOctDualDispatch.Request("EK00003000\n", 1),
      LabL1SepOctDualDispatch.Request("EK00003000", 0),
      LabL1SepOctDualDispatch.Request("EK00003000", 87001)
    )
    for (r in bad) {
      assertThrows(IllegalArgumentException::class.java) {
        LabL1SepOctDualDispatch.expectedMarker(r,id)
      }
      assertThrows(IllegalArgumentException::class.java) {
        LabL1SepOctDualDispatch.encodeClosedReceipt(r,id,1,1,tokens,tokens)
      }
    }
    for (badId in listOf("", "2".repeat(25), "10\n", "../x", " 1")) {
      assertThrows(IllegalArgumentException::class.java) {
        LabL1SepOctDualDispatch.expectedMarker(request,badId)
      }
    }
  }

  @Test fun rejectsAlternatedRolePinsExtraFieldsWhitespaceTypeAndSymlinkInGlobalMarker() {
    val root = Files.createTempDirectory("v-sepoct-wire").toFile()
    try {
      val lab = File(root, "issue13_cloud500_diag").apply { mkdir() }
      val marker = File(lab, "l1-native-inflight.json")
      val correct = LabL1SepOctDualDispatch.expectedMarker(request,id)
      val sortedPin = "bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005"
      val drawPin = "fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1"
      for (bad in listOf(
        correct.replace(drawPin, sortedPin),
        correct.replace("\"draw_bytes\":165808376", "\"draw_bytes\":135200171"),
        correct.replace("\"draw_page\":87000", "\"draw_page\":87000.0"),
        correct.replace("\"version\":6", "\"version\":6.0"),
        correct.replace("\"version\":6", "\"version\":6,\"unknown\":0"),
        correct.replace("\"version\":6", "\"version\": 6"),
        correct + " ".repeat(1024)
      )) {
        marker.writeText(bad)
        assertThrows(IllegalStateException::class.java) {
          LabL1SepOctDualDispatch.requireMarker(root,request,id)
        }
        assertEquals(bad, marker.readText())
      }
      marker.delete()
      val actual = File(lab, "sentinel.json").apply { writeText(correct) }
      Files.createSymbolicLink(marker.toPath(), actual.toPath())
      assertThrows(IllegalStateException::class.java) {
        LabL1SepOctDualDispatch.requireMarker(root,request,id)
      }
      assertTrue(Files.isSymbolicLink(marker.toPath()))
      assertEquals(correct, actual.readText())
    } finally {
      root.deleteRecursively()
    }
  }

  @Test fun receiptFull50AndOrderBoundariesNoMissPromotion() {
    val good = LabL1SepOctDualDispatch.encodeClosedReceipt(request,id,87000,17,tokens.reversed(),tokens)
    assertTrue(good.contains("\"global_not_win\":\"HOLD\""))
    assertTrue(good.contains("\"renderer_closed\":true,\"lease_released\":true"))
    assertTrue(good.toByteArray().size <= 4096)
    val repeated = tokens.dropLast(1) + tokens.first()
    val noCandidate = (3100..3149).map { "EK"+it.toString().padStart(8,'0') }
    for ((d,s) in listOf(
      tokens.dropLast(1) to tokens,
      repeated to tokens,
      tokens to repeated,
      tokens to tokens.reversed(),
      noCandidate to tokens,
      tokens to noCandidate
    )) {
      assertThrows(IllegalArgumentException::class.java) {
        LabL1SepOctDualDispatch.encodeClosedReceipt(request,id,1,1,d,s)
      }
    }
    for (bad in listOf(0,18)) {
      assertThrows(IllegalArgumentException::class.java) {
        LabL1SepOctDualDispatch.encodeClosedReceipt(request,id,1,bad,tokens,tokens)
      }
    }
  }
}
