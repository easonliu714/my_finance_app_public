package me.movenext.flutter_pdf_text

import java.io.File
import java.nio.file.Files
import org.junit.Assert.*
import org.junit.Test

class LabL1SepOctPlatformPositiveSessionAdmissionTest {
  @Test fun appPrivateDistinctFilesAllowedAcrossRoots() {
    val outer = Files.createTempDirectory("lab-sep-oct-android-admission").toFile()
    try {
      val files = File(outer, "files").apply { mkdir() }
      val cache = File(outer, "cache").apply { mkdir() }
      val draw = File(files, "draw.pdf").apply { writeText("draw") }
      val sorted = File(cache, "sorted.pdf").apply { writeText("sorted") }
      LabL1SepOctPlatformPositiveSession.requireDistinctPrivateSources(
        draw, sorted, files, cache)
      // Admission only: no PdfRenderer invocation here.
    } finally { outer.deleteRecursively() }
  }

  @Test fun outsideLinkHardlinkAndSamePathRejected() {
    val outer = Files.createTempDirectory("lab-sep-oct-android-admission").toFile()
    try {
      val files = File(outer, "files").apply { mkdir() }
      val cache = File(outer, "cache").apply { mkdir() }
      val draw = File(files, "draw.pdf").apply { writeText("draw") }
      val outside = File(outer, "outside.pdf").apply { writeText("outside") }
      val symbolic = File(cache, "symbolic.pdf")
      val hard = File(cache, "hard.pdf")
      Files.createSymbolicLink(symbolic.toPath(), draw.toPath())
      Files.createLink(hard.toPath(), draw.toPath())
      for (bad in listOf(draw, outside, symbolic, hard, File(cache, "missing.pdf"))) {
        assertThrows(IllegalStateException::class.java) {
          LabL1SepOctPlatformPositiveSession.requireDistinctPrivateSources(
            draw, bad, files, cache)
        }
      }
    } finally { outer.deleteRecursively() }
  }
}
