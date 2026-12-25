package me.movenext.flutter_pdf_text

import java.io.File
import java.io.RandomAccessFile
import java.nio.file.Files
import java.security.MessageDigest
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class LabL1SepOctVerifiedSnapshotVTest {
  private val period = "115-09-10"
  private val tier = "cloud-500"
  private val sorted = LabL1PeriodSourceIdentity.SepOctRole.SORTED
  private val draw = LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER
  private val sortedPin = "bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005"
  private val drawPin = "fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1"

  private fun actual(role: LabL1PeriodSourceIdentity.SepOctRole): File {
    val path = System.getenv(if (role == sorted) "LAB_C500_SORTED_PDF" else "LAB_C500_DRAW_PDF")
    assumeTrue("actual official PDF not supplied", path != null)
    return File(path!!)
  }

  private fun digest(handle: RandomAccessFile): String {
    handle.seek(0)
    val hash = MessageDigest.getInstance("SHA-256")
    val buffer = ByteArray(65536)
    while (true) {
      val n = handle.read(buffer)
      if (n < 0) break
      hash.update(buffer, 0, n)
    }
    return hash.digest().joinToString("") { "%02x".format(it.toInt() and 255) }
  }

  @Test fun descriptorExactAuthorityAndLegacyIsolation() {
    val s = LabL1PeriodSourceIdentity.requireSepOctPinned(period, tier, sorted)
    val d = LabL1PeriodSourceIdentity.requireSepOctPinned(period, tier, draw)
    assertEquals("2026-11-25", s.publicationDate)
    assertEquals("2026-11-25", d.publicationDate)
    assertEquals("https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_sorted_AI_D.pdf", s.url)
    assertEquals("https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_AI_D.pdf", d.url)
    assertEquals("115-09-10_cloud-500_SORTED_${sortedPin}_cloud500-source-v1", s.storageNamespace())
    assertEquals("115-09-10_cloud-500_DRAW_ORDER_${drawPin}_cloud500-source-v1", d.storageNamespace())
    assertEquals(87000, s.pageCount)
    assertEquals(87000, d.pageCount)
    assertEquals(4350000, s.officialGroupCount)
    assertEquals(4350000, d.officialGroupCount)
    assertEquals(135200171L, s.bytes)
    assertEquals(165808376L, d.bytes)
    val old = LabL1PeriodSourceIdentity.requirePinned("115-07-08", tier)
    assertEquals("f50d0dcebc7497c51ce2eea9da9525232e638fdc4103decc6a8e0a1c1dac5571", old.sha256)
    assertEquals(135200798L, old.bytes)
    assertEquals("L1_PERIOD_SOURCE_UNPINNED", assertThrows(IllegalStateException::class.java) {
      LabL1PeriodSourceIdentity.requirePinned("115-05-06", tier)
    }.message)
    assertThrows(IllegalStateException::class.java) {
      LabL1PeriodSourceIdentity.requirePinned(period, tier)
    }
    for (bad in listOf("115-05-06", "115-07-08", "115-09-10 ", "115-11-12")) {
      assertThrows(IllegalStateException::class.java) {
        LabL1PeriodSourceIdentity.requireSepOctPinned(bad, tier, sorted)
      }
    }
    val maySorted = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(LabL1MayJuneDualPdfOracle.Role.SORTED)
    val mayDraw = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER)
    assertEquals(Pair(119769589L, "1efe4dcc5af410c9b5cfaf3ca605c2b8aea1e9259a4f16ebd8f8b9ea7110d0fe"), maySorted)
    assertEquals(Pair(146461156L, "bd80ee884233f7f38ad9004622d2bb004204f2dca50de373788e022c7018dba6"), mayDraw)
  }

  @Test fun immutableUnlinkedFdSurvivesSameLengthMutationAndPathReplacement() {
    val official = actual(sorted)
    val root = Files.createTempDirectory("v-sepoct-source").toFile()
    val cache = Files.createTempDirectory("v-sepoct-cache").toFile()
    try {
      val source = official.copyTo(File(root, "selected.pdf"))
      val originalLength = source.length()
      LabL1VerifiedPdfSnapshot.openSepOct(source, root, cache, period, tier, sorted).use { fd ->
        assertEquals(sortedPin, fd.identity.sha256)
        assertTrue(cache.listFiles()!!.isEmpty())
        RandomAccessFile(source, "rw").use { mutable ->
          mutable.seek(1024)
          val original = mutable.read()
          assertTrue(original >= 0)
          mutable.seek(1024)
          mutable.write(original xor 1)
        }
        assertEquals(originalLength, source.length())
        assertEquals(sortedPin, digest(fd.readOnlyFile))
        assertEquals("L1_SNAPSHOT_SHA_MISMATCH", assertThrows(IllegalStateException::class.java) {
          LabL1VerifiedPdfSnapshot.openSepOct(source, root, cache, period, tier, sorted)
        }.message)
        assertTrue(cache.listFiles()!!.isEmpty())
        assertTrue(source.delete())
        source.writeText("%PDF-\n%%EOF")
        assertEquals(sortedPin, digest(fd.readOnlyFile))
        assertEquals(originalLength, fd.readOnlyFile.length())
        assertTrue(cache.listFiles()!!.isEmpty())
        assertThrows(java.io.IOException::class.java) { fd.readOnlyFile.writeByte(0) }
      }
      assertTrue(cache.listFiles()!!.isEmpty())
    } finally {
      root.deleteRecursively()
      cache.deleteRecursively()
    }
  }

  @Test fun roleSwapAndOutsideRootRejectWithoutRetainingSnapshot() {
    val s = actual(sorted)
    val d = actual(draw)
    val cache = Files.createTempDirectory("v-sepoct-cache").toFile()
    val unrelated = Files.createTempDirectory("v-sepoct-unrelated").toFile()
    try {
      assertEquals("L1_SNAPSHOT_BYTES_MISMATCH", assertThrows(IllegalStateException::class.java) {
        LabL1VerifiedPdfSnapshot.openSepOct(d, d.parentFile, cache, period, tier, sorted)
      }.message)
      assertEquals("L1_SNAPSHOT_BYTES_MISMATCH", assertThrows(IllegalStateException::class.java) {
        LabL1VerifiedPdfSnapshot.openSepOct(s, s.parentFile, cache, period, tier, draw)
      }.message)
      assertEquals("L1_SNAPSHOT_SOURCE_OUTSIDE_APP_FILES", assertThrows(IllegalStateException::class.java) {
        LabL1VerifiedPdfSnapshot.openSepOct(s, unrelated, cache, period, tier, sorted)
      }.message)
      assertTrue(cache.listFiles()!!.isEmpty())
    } finally {
      cache.deleteRecursively()
      unrelated.deleteRecursively()
    }
  }

  @Test fun drawFdIndependentFullHashAndClosedLifecycle() {
    val d = actual(draw)
    val cache = Files.createTempDirectory("v-sepoct-cache").toFile()
    try {
      val fd = LabL1VerifiedPdfSnapshot.openSepOct(d, d.parentFile, cache, period, tier, draw)
      fd.use {
        assertEquals(drawPin, digest(it.readOnlyFile))
        assertEquals(165808376L, it.readOnlyFile.length())
      }
      assertThrows(java.io.IOException::class.java) { fd.readOnlyFile.seek(0) }
      assertTrue(cache.listFiles()!!.isEmpty())
    } finally {
      cache.deleteRecursively()
    }
  }
}
