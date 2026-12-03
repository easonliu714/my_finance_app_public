package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Test

class LabL1MayJuneDualDispatchTest {
  private val api = LabL1MayJuneDualDispatch
  private val id = "123456789012345678901234"
  private val request = LabL1MayJuneDualDispatch.Request("AA00000000", 77000)
  private fun rejects(block: () -> Unit) {
    try { block(); fail("Expected HOLD") }
    catch (_: IllegalArgumentException) { }
    catch (_: IllegalStateException) { }
  }

  @Test fun strictCommandNeverFallsThroughToGenericRoute() {
    assertEquals(request, api.parse("LAB_MAY_JUNE_DUAL_POSITIVE:AA00000000:77000"))
    assertNull(api.parse("LAB_MAY_JUNE_DRAW_PAGE:1"))
    for (bad in listOf("LAB_MAY_JUNE_DUAL_POSITIVE", "LAB_MAY_JUNE_DUAL_POSITIVE:aa00000000:1",
        "LAB_MAY_JUNE_DUAL_POSITIVE:AA00000000:01",
        "LAB_MAY_JUNE_DUAL_POSITIVE:AA00000000:77001",
        "LAB_MAY_JUNE_DUAL_POSITIVE:AA00000000:1\n")) rejects { api.parse(bad) }
  }

  @Test fun exactDartMarkerRequiredWithoutModification() {
    val root = Files.createTempDirectory("v5-marker").toFile().canonicalFile
    try {
      val lab = File(root, "issue13_cloud500_diag").apply { mkdir() }
      val marker = File(lab, "l1-native-inflight.json")
      val exact = api.expectedMarker(request, id)
      val drawSha = "bd80ee884233f7f38ad9004622d2bb004204f2dca50de373788e022c7018dba6"
      val sortedSha = "1efe4dcc5af410c9b5cfaf3ca605c2b8aea1e9259a4f16ebd8f8b9ea7110d0fe"
      assertEquals("""{"version":5,"operation":"may_june_dual_positive","candidate":"AA00000000","draw_page":77000,"request_id":"$id","draw_sha256":"$drawSha","sorted_sha256":"$sortedSha"}""" + "\n", exact)
      rejects { api.requireMarker(root, request, id) }
      for (bad in listOf("", exact.trimEnd(), exact + exact,
          exact.replace(id, "999"), exact.replace("77000", "76999"),
          exact.replace(drawSha, sortedSha), "x".repeat(513))) {
        marker.writeText(bad)
        rejects { api.requireMarker(root, request, id) }
        assertEquals(bad, marker.readText())
      }
      marker.writeText(exact)
      api.requireMarker(root, request, id)
      assertEquals(exact, marker.readText())
      marker.delete()
      val outside = File(root, "other.json").apply { writeText(exact) }
      Files.createSymbolicLink(marker.toPath(), outside.toPath())
      rejects { api.requireMarker(root, request, id) }
      assertEquals(exact, outside.readText())
    } finally { root.deleteRecursively() }
  }

  @Test fun channelAdmissionRequiresMatchingReservationAndNewReceipt() {
    val root = Files.createTempDirectory("v5-channel").toFile().canonicalFile
    try {
      val lab = File(root, "issue13_cloud500_diag").apply { mkdir() }
      val marker = File(lab, "l1-native-inflight.json")
      val receipt = File(lab, "platform_probe_$id.json")
      val draw = File(root, "draw.pdf").path
      val sorted = File(root, "sorted.pdf").path
      val command = "LAB_MAY_JUNE_DUAL_POSITIVE:AA00000000:77000"
      fun admit(has: Boolean, value: Any?, raw: String = command,
                output: String = receipt.path): String? =
        api.admitChannel(root, draw, output, id, raw, has, value)

      rejects { admit(true, sorted) }
      val exact = api.expectedMarker(request, id)
      marker.writeText(exact)
      assertEquals(sorted, admit(true, sorted))
      assertFalse(receipt.exists())
      assertEquals(exact, marker.readText())
      for (value in listOf(null, "", " ", 42, draw)) {
        rejects { admit(true, value) }
      }
      rejects { admit(false, sorted) }
      rejects { admit(true, sorted, "LAB_MAY_JUNE_DUAL_POSITIVE") }
      rejects { admit(true, sorted, "LAB_MAY_JUNE_DUAL_POSITIVE:AA00000001:77000") }
      rejects { admit(true, sorted, "LAB_MAY_JUNE_DUAL_POSITIVE:AA00000000:1") }
      rejects { admit(true, sorted, output = File(root, receipt.name).path) }
      receipt.writeText("retained")
      rejects { admit(true, sorted) }
      assertEquals("retained", receipt.readText())
      assertEquals(exact, marker.readText())
    } finally { root.deleteRecursively() }
  }

  @Test fun channelLegacyRoutesNeverAcceptDualExtra() {
    val root = Files.createTempDirectory("v5-legacy").toFile()
    try {
      for (command in listOf("", "LAB_L1_EXPORT:73", "LAB_MAY_JUNE_DRAW_PAGE:1")) {
        assertNull(api.admitChannel(root, "draw", "receipt", id, command, false, null))
        for (value in listOf(null, "", "sorted", 42)) {
          rejects { api.admitChannel(root, "draw", "receipt", id, command, true, value) }
        }
      }
    } finally { root.deleteRecursively() }
  }

  @Test fun finalPayloadUsesUtf8ByteLimitNotCharacterCount() {
    assertEquals("x".repeat(4096), api.requireBounded("x".repeat(4096)))
    rejects { api.requireBounded("x".repeat(4097)) }
    rejects { api.requireBounded("中".repeat(1366)) }
  }
}
