package me.movenext.flutter_pdf_text

import android.annotation.TargetApi
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.ParcelFileDescriptor
import java.io.File
import java.nio.file.Files
import java.nio.file.LinkOption

/**
 * One 115-09-10 native session reads role-pinned immutable FDs sequentially.
 * No service dispatch, terminal publication or lease flags are emitted here.
 * The caller must own the global V6 reservation and isolated worker lease.
 */
internal object LabL1SepOctPlatformPositiveSession {
  private val identity = LabL1PeriodSourceIdentity
  private val drawRole = LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER
  private val sortedRole = LabL1PeriodSourceIdentity.SepOctRole.SORTED

  private fun rootFor(file: File, filesRoot: File, cacheRoot: File): File {
    val canonical = file.canonicalFile
    val allowed = listOf(filesRoot.canonicalFile, cacheRoot.canonicalFile)
    if (!Files.isRegularFile(file.toPath(), LinkOption.NOFOLLOW_LINKS)) {
      throw IllegalStateException("L1_SEP_OCT_SOURCE_PRIVATE_FILE_HOLD")
    }
    return allowed.firstOrNull { root ->
      root.isDirectory && canonical.path.startsWith(root.path + File.separator)
    } ?: throw IllegalStateException("L1_SEP_OCT_SOURCE_PRIVATE_FILE_HOLD")
  }

  internal fun requirePrivateSortedSource(file: File, filesRoot: File, cacheRoot: File) {
    rootFor(file, filesRoot, cacheRoot)
  }

  /** Native admission rechecks both paths even after host/UI verification. */
  internal fun requireDistinctPrivateSources(
    draw: File, sorted: File, filesRoot: File, cacheRoot: File
  ) {
    rootFor(draw, filesRoot, cacheRoot)
    rootFor(sorted, filesRoot, cacheRoot)
    if (Files.isSameFile(draw.toPath(), sorted.toPath())) {
      throw IllegalStateException("L1_SEP_OCT_SOURCE_ROLE_ALIAS_HOLD")
    }
  }

  @TargetApi(35)
  private fun <T> withRole(
    file: File, filesRoot: File, cacheRoot: File,
    role: LabL1PeriodSourceIdentity.SepOctRole,
    onRead: (LabL1PeriodSourceIdentity.SepOctRole, Int) -> Unit,
    collect: (LabL1PeriodSourceIdentity.SepOctPinned, Int, (Int) -> String) -> T
  ): T {
    val root = rootFor(file, filesRoot, cacheRoot)
    return LabL1VerifiedPdfSnapshot.openSepOct(
      file, root, cacheRoot, identity.sepOctPeriod, identity.cloud500Tier, role
    ).use { snapshot ->
      val descriptor = ParcelFileDescriptor.dup(snapshot.readOnlyFile.fd)
      val renderer = try {
        PdfRenderer(descriptor)
      } catch (error: Throwable) {
        descriptor.close()
        throw error
      }
      // PdfRenderer owns the duplicate after construction.
      try {
        if (renderer.pageCount != snapshot.identity.pageCount) {
          throw IllegalStateException("L1_SEP_OCT_RENDERER_PAGE_COUNT_HOLD")
        }
        collect(snapshot.identity, renderer.pageCount) { page ->
          onRead(role, page)
          LabL1MayJunePlatformPositiveSession.readPageText(
            renderer, page, "L1_SEP_OCT_TEXT_BUDGET_HOLD")
        }
      } finally {
        renderer.close()
      }
    }
  }

  @TargetApi(35)
  fun executeSortedGap(
    sortedFile: File, filesRoot: File, cacheRoot: File, candidate: String,
    onRead: (Int) -> Unit = {}
  ): LabL1SepOctSortedGapSearch.Gap {
    if (Build.VERSION.SDK_INT < 35) {
      throw IllegalStateException("L1_SEP_OCT_UNSUPPORTED_SDK")
    }
    return withRole(sortedFile, filesRoot, cacheRoot, sortedRole,
      { _, number -> onRead(number) }) { source, count, read ->
      LabL1SepOctSortedGapSearch.find(candidate, count, source, read)
    }
  }

  @TargetApi(35)
  fun execute(
    drawFile: File, sortedFile: File, filesRoot: File, cacheRoot: File,
    request: LabL1SepOctDualDispatch.Request,
    onRead: (LabL1PeriodSourceIdentity.SepOctRole, Int) -> Unit = { _, _ -> }
  ): LabL1SepOctPositiveCollector.Positive {
    requireDistinctPrivateSources(drawFile, sortedFile, filesRoot, cacheRoot)
    if (Build.VERSION.SDK_INT < 35) {
      throw IllegalStateException("L1_SEP_OCT_UNSUPPORTED_SDK")
    }
    // The first withRole returns only after draw renderer and verified FD
    // close; sorted snapshot does not open while draw remains resident.
    val draw = withRole(drawFile, filesRoot, cacheRoot, drawRole, onRead) {
      source, count, read ->
      LabL1SepOctPositiveCollector.collectDraw(request, source, count, read)
    }
    val sorted = withRole(sortedFile, filesRoot, cacheRoot, sortedRole, onRead) {
      source, count, read ->
      LabL1SepOctPositiveCollector.collectSorted(request, source, count, read)
    }
    return LabL1SepOctPositiveCollector.combine(request, draw, sorted)
  }
}
