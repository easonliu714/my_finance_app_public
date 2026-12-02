package me.movenext.flutter_pdf_text

import android.annotation.TargetApi
import android.graphics.pdf.PdfRenderer
import android.os.Build
import android.os.ParcelFileDescriptor
import java.io.File

/**
 * One native invocation owns both point-of-use reads. Only independently
 * rehashed, role-pinned read-only snapshots enter the renderer. Close each
 * renderer before opening the other; never hold two large PDFs concurrently.
 *
 * This is a Lab worker core. Channel/isolated-service dispatch and durable
 * terminal custody must be wired separately before real-device use.
 */
internal object LabL1MayJunePlatformPositiveSession {
  private val oracle = LabL1MayJuneDualPdfOracle
  private val drawRole = LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER
  private val sortedRole = LabL1MayJuneDualPdfOracle.Role.SORTED
  private val full10 = Regex("[A-Z]{2}[0-9]{8}")

  internal fun requireRequest(candidate: String, drawPage: Int) {
    if (!full10.matches(candidate) ||
        drawPage !in 1..LabL1MayJuneOwnerAttestedBytePair.expectedPageCount) {
      throw IllegalStateException("L1_OWNER_DUAL_REQUEST_INVALID")
    }
  }

  private fun requireSource(
    source: LabL1MayJuneDualPdfOracle.Source,
    role: LabL1MayJuneDualPdfOracle.Role,
    count: Int
  ) {
    val pin = LabL1MayJuneOwnerAttestedBytePair.pinnedRole(role)
    val uri = if (role == drawRole) oracle.drawOrderUri else oracle.sortedUri
    if (source.role != role || source.bytes != pin.first || source.sha256 != pin.second ||
        source.uri != uri || source.period != LabL1PeriodSourceIdentity.mayJunePeriod ||
        source.tier != LabL1PeriodSourceIdentity.cloud500Tier ||
        source.parserVersion != LabL1PeriodSourceIdentity.parserVersion ||
        count != LabL1MayJuneOwnerAttestedBytePair.expectedPageCount) {
      throw IllegalStateException("L1_OWNER_DUAL_SOURCE_HOLD")
    }
  }

  // Pure collector seams exercise page selection and bounds in host JVM tests.
  // Their synthetic outputs are NOT native custody; only execute owns that.
  internal fun collectDraw(
    source: LabL1MayJuneDualPdfOracle.Source, count: Int,
    candidate: String, drawPage: Int, readText: (Int) -> String
  ): LabL1MayJuneDualPdfOracle.Probe? {
    requireRequest(candidate, drawPage)
    requireSource(source, drawRole, count)
    val tokens = LabL1MayJuneDrawPage.extract(readText(drawPage))
    if (candidate !in tokens) return null
    return LabL1MayJuneDualPdfOracle.Probe(
      source, candidate, true, drawPage, candidate, tokens, count, 1, true)
  }

  internal fun collectSorted(
    source: LabL1MayJuneDualPdfOracle.Source, count: Int,
    candidate: String, readText: (Int) -> String
  ): LabL1MayJuneDualPdfOracle.Probe? {
    requireRequest(candidate, 1)
    requireSource(source, sortedRole, count)
    var reads = 0
    val match = LabL1MayJuneSortedSearch.find(candidate, count) { page ->
      reads++
      readText(page)
    } ?: return null
    return LabL1MayJuneDualPdfOracle.Probe(
      source, candidate, true, match.page, candidate, match.tokens, count, reads, true)
  }

  @TargetApi(35)
  internal fun readPageText(renderer: PdfRenderer, number: Int, budgetError: String): String {
    val text = StringBuilder()
    renderer.openPage(number - 1).use { page ->
      for (piece in page.textContents) {
        val part = piece.text
        if (part.length > LabL1MayJuneDrawPage.maxTextChars - text.length - 1) {
          throw IllegalStateException(budgetError)
        }
        if (text.isNotEmpty()) text.append('\n')
        text.append(part)
      }
    }
    return text.toString()
  }

  @TargetApi(35)
  private fun withRole(
    file: File, filesRoot: File, cacheRoot: File,
    role: LabL1MayJuneDualPdfOracle.Role,
    collect: (LabL1MayJuneDualPdfOracle.Source, Int, (Int) -> String) ->
      LabL1MayJuneDualPdfOracle.Probe?,
    onRead: (LabL1MayJuneDualPdfOracle.Role, Int) -> Unit
  ): LabL1MayJuneDualPdfOracle.Probe? {
    val cache = cacheRoot.canonicalFile
    val root = if (file.canonicalFile.path.startsWith(cache.path + File.separator))
      cache else filesRoot
    return LabL1VerifiedPdfSnapshot.openOwner(file, root, cache, role).use { snapshot ->
      val source = LabL1MayJuneDualPdfOracle.Source(
        LabL1PeriodSourceIdentity.mayJunePeriod, LabL1PeriodSourceIdentity.cloud500Tier,
        snapshot.role, if (role == drawRole) oracle.drawOrderUri else oracle.sortedUri,
        snapshot.bytes, snapshot.sha256, LabL1PeriodSourceIdentity.parserVersion)
      val descriptor = ParcelFileDescriptor.dup(snapshot.readOnlyFile.fd)
      val renderer = try { PdfRenderer(descriptor) } catch (error: Throwable) {
        descriptor.close()
        throw error
      }
      // PdfRenderer owns the duplicated descriptor after construction.
      try {
        collect(source, renderer.pageCount) { number ->
          onRead(role, number)
          readPageText(renderer, number, "L1_OWNER_DUAL_TEXT_BUDGET_HOLD")
        }
      } finally {
        renderer.close()
      }
    }
  }

  // Freeze a detached token list before crossing the evidence consumer boundary.
  internal fun immutableEvidence(probe: LabL1MayJuneDualPdfOracle.Probe): LabL1MayJuneDualPdfOracle.Probe =
    probe.copy(pageTokens = java.util.Collections.unmodifiableList(ArrayList(probe.pageTokens)))

  @TargetApi(35)
  fun execute(
    drawFile: File, sortedFile: File, filesRoot: File, cacheRoot: File,
    candidate: String, drawPage: Int,
    onRead: (LabL1MayJuneDualPdfOracle.Role, Int) -> Unit = { _, _ -> }
  ): LabL1MayJuneDualPdfOracle.Outcome = executeWithEvidence(
    drawFile, sortedFile, filesRoot, cacheRoot, candidate, drawPage, onRead) { _, _ -> }

  // Only gate-admitted probes from this invocation reach the evidence consumer.
  @TargetApi(35)
  internal fun executeWithEvidence(
    drawFile: File, sortedFile: File, filesRoot: File, cacheRoot: File,
    candidate: String, drawPage: Int,
    onRead: (LabL1MayJuneDualPdfOracle.Role, Int) -> Unit,
    onPositiveEvidence: (LabL1MayJuneDualPdfOracle.Probe, LabL1MayJuneDualPdfOracle.Probe) -> Unit
  ): LabL1MayJuneDualPdfOracle.Outcome {
    requireRequest(candidate, drawPage)
    if (drawFile.canonicalFile == sortedFile.canonicalFile) {
      throw IllegalStateException("L1_OWNER_DUAL_ROLE_DUPLICATE")
    }
    if (Build.VERSION.SDK_INT < 35) {
      return LabL1MayJuneDualPdfOracle.Outcome.Hold("L1_OWNER_DUAL_UNSUPPORTED_SDK")
    }
    val draw = withRole(drawFile, filesRoot, cacheRoot, drawRole,
      { source, count, read -> collectDraw(source, count, candidate, drawPage, read) },
      onRead) ?: return LabL1MayJuneDualPdfOracle.Outcome.Hold("L1_OWNER_DUAL_DRAW_MISS")
    val sorted = withRole(sortedFile, filesRoot, cacheRoot, sortedRole,
      { source, count, read -> collectSorted(source, count, candidate, read) },
      onRead) ?: return LabL1MayJuneDualPdfOracle.Outcome.Hold("L1_OWNER_DUAL_SORTED_MISS")
    // Both sources came from the verified descriptors opened by this invocation,
    // not caller metadata. Bind only these locally collected probe instances.
    val pair = LabL1MayJuneOwnerAttestedBytePair.VerifiedPair.fromVerifiedManifest(
      LabL1MayJuneOwnerAttestedBytePair.Manifest(
        LabL1PeriodSourceIdentity.mayJunePeriod, LabL1PeriodSourceIdentity.cloud500Tier,
        sorted.source.bytes, sorted.source.sha256, draw.source.bytes, draw.source.sha256))
    return admitCollectedEvidence(pair, draw, sorted, onPositiveEvidence)
  }

  /** Stage an immutable V5 receipt only from this invocation's admitted pair.
   * The caller must still defer terminal publication until service cleanup.
   * A HOLD or failure yields no complete receipt.
   */
  @TargetApi(35)
  internal fun executeForReceipt(
    drawFile: File, sortedFile: File, filesRoot: File, cacheRoot: File,
    requestId: String, candidate: String, drawPage: Int,
    onRead: (LabL1MayJuneDualPdfOracle.Role, Int) -> Unit
  ): Pair<LabL1MayJuneDualPdfOracle.Outcome, String?> {
    LabL1MayJunePositiveReceipt.requireRequestId(requestId)
    var evidence: Pair<LabL1MayJuneDualPdfOracle.Probe, LabL1MayJuneDualPdfOracle.Probe>? = null
    val outcome = executeWithEvidence(
      drawFile, sortedFile, filesRoot, cacheRoot, candidate, drawPage, onRead
    ) { draw, sorted ->
      check(evidence == null) { "L1_OWNER_DUAL_DUPLICATE_EVIDENCE" }
      evidence = draw to sorted
    }
    if (outcome !is LabL1MayJuneDualPdfOracle.Outcome.PositiveCandidate) {
      check(evidence == null) { "L1_OWNER_DUAL_UNEXPECTED_EVIDENCE" }
      return outcome to null
    }
    val pair = checkNotNull(evidence) { "L1_OWNER_DUAL_MISSING_EVIDENCE" }
    return outcome to LabL1MayJunePositiveReceipt.encode(
      requestId, candidate, drawPage, outcome, pair.first, pair.second)
  }

  // Internal admission seam: executeWithEvidence supplies only probes read
  // by its own verified descriptors. Host tests use synthetic probes; this
  // function alone is not a point-of-use custody or official-source proof.
  internal fun admitCollectedEvidence(
    pair: LabL1MayJuneOwnerAttestedBytePair.VerifiedPair,
    draw: LabL1MayJuneDualPdfOracle.Probe,
    sorted: LabL1MayJuneDualPdfOracle.Probe,
    onPositiveEvidence: (LabL1MayJuneDualPdfOracle.Probe, LabL1MayJuneDualPdfOracle.Probe) -> Unit
  ): LabL1MayJuneDualPdfOracle.Outcome {
    val outcome = LabL1MayJuneOwnerPositiveGate.check(pair, draw, sorted) { a, b ->
      a === draw && b === sorted
    }
    if (outcome is LabL1MayJuneDualPdfOracle.Outcome.PositiveCandidate) {
      onPositiveEvidence(immutableEvidence(draw), immutableEvidence(sorted))
    }
    return outcome
  }
}
