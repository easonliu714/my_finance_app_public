package me.movenext.flutter_pdf_text

import java.io.File
import java.io.RandomAccessFile
import java.io.IOException
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class LabL1SepOctVerifiedSnapshotTest {
  private val period = "115-09-10"
  private val tier = "cloud-500"
  private val sorted = LabL1PeriodSourceIdentity.SepOctRole.SORTED
  private val draw = LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER

  @Test fun fixedRoleDescriptorsMatchDistinctOfficialPins() {
    val s = LabL1PeriodSourceIdentity.requireSepOctPinned(period, tier, sorted)
    val d = LabL1PeriodSourceIdentity.requireSepOctPinned(period, tier, draw)
    assertEquals(135200171L, s.bytes)
    assertEquals(165808376L, d.bytes)
    assertEquals("bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005", s.sha256)
    assertEquals("fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1", d.sha256)
    assertEquals(87000, s.pageCount)
    assertEquals(87000, d.pageCount)
    assertEquals(4350000, s.officialGroupCount)
    assertTrue(s.storageNamespace().contains("115-09-10_cloud-500_SORTED"))
    assertTrue(d.storageNamespace().contains("115-09-10_cloud-500_DRAW_ORDER"))
    assertNotEquals(s.storageNamespace(), d.storageNamespace())
  }

  @Test fun oldScopesRemainSeparateAndNewDoesNotEnterLegacy() {
    assertEquals(LabOfficialPdfPreflight.OFFICIAL_SHA256,
      LabL1PeriodSourceIdentity.requirePinned("115-07-08", tier).sha256)
    assertThrows(IllegalStateException::class.java) {
      LabL1PeriodSourceIdentity.requirePinned(period, tier)
    }
    assertThrows(IllegalStateException::class.java) {
      LabL1PeriodSourceIdentity.requirePinned("115-05-06", tier)
    }
    assertThrows(IllegalStateException::class.java) {
      LabL1PeriodSourceIdentity.requireSepOctPinned("115-05-06", tier, sorted)
    }
    assertThrows(IllegalStateException::class.java) {
      LabL1PeriodSourceIdentity.requireSepOctPinned(period, "cloud-1000", draw)
    }
  }

  @Test fun wrongLengthAndSameLengthWrongHashRefusedWithoutRetainedSnapshot() {
    val root = java.nio.file.Files.createTempDirectory("sep-oct-source").toFile()
    val cache = java.nio.file.Files.createTempDirectory("sep-oct-cache").toFile()
    try {
      val source = File(root, "bad.pdf")
      source.writeText("%PDF-\n%%EOF")
      assertThrows(IllegalStateException::class.java) {
        LabL1VerifiedPdfSnapshot.openSepOct(source, root, cache, period, tier, sorted)
      }
      RandomAccessFile(source, "rw").use { it.setLength(135200171L) }
      val error = assertThrows(IllegalStateException::class.java) {
        LabL1VerifiedPdfSnapshot.openSepOct(source, root, cache, period, tier, sorted)
      }
      assertEquals("L1_SNAPSHOT_SHA_MISMATCH", error.message)
      assertTrue(cache.listFiles()!!.isEmpty())
    } finally {
      root.deleteRecursively()
      cache.deleteRecursively()
    }
  }

  @Test fun actualPairUsesDistinctReadOnlyUnlinkedDescriptorsAndRejectsSwap() {
    val s = System.getenv("LAB_C500_SORTED_PDF")
    val d = System.getenv("LAB_C500_DRAW_PDF")
    assumeTrue(s != null && d != null)
    val sortedFile = File(s!!)
    val drawFile = File(d!!)
    val cache = java.nio.file.Files.createTempDirectory("sep-oct-cache").toFile()
    try {
      for ((file, role) in listOf(sortedFile to sorted, drawFile to draw)) {
        val expected = LabL1PeriodSourceIdentity.requireSepOctPinned(period, tier, role)
        LabL1VerifiedPdfSnapshot.openSepOct(
          file, file.parentFile, cache, period, tier, role
        ).use { snapshot ->
          assertEquals(expected, snapshot.identity)
          assertTrue(cache.listFiles()!!.isEmpty())
          val prefix = ByteArray(5)
          snapshot.readOnlyFile.readFully(prefix)
          assertEquals("%PDF-", String(prefix, Charsets.US_ASCII))
          assertEquals(expected.bytes, snapshot.readOnlyFile.length())
          assertThrows(IOException::class.java) { snapshot.readOnlyFile.write(0) }
        }
      }
      assertThrows(IllegalStateException::class.java) {
        LabL1VerifiedPdfSnapshot.openSepOct(
          drawFile, drawFile.parentFile, cache, period, tier, sorted)
      }
      assertTrue(cache.listFiles()!!.isEmpty())
    } finally {
      cache.deleteRecursively()
    }
  }
}
