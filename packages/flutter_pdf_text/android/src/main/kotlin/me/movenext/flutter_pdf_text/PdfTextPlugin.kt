package me.movenext.flutter_pdf_text

import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import androidx.annotation.NonNull
import androidx.core.content.FileProvider
import com.tom_roush.pdfbox.io.MemoryUsageSetting
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.text.PDFTextStripper
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.legere.pdfiumandroid.PdfDocument as PdfiumDocument
import io.legere.pdfiumandroid.PdfiumCore
import java.io.File
import java.io.FileOutputStream
import java.util.UUID
import java.util.concurrent.ConcurrentHashMap
import kotlin.concurrent.thread

/** PdfTextPlugin */
class PdfTextPlugin: FlutterPlugin, MethodCallHandler {

  private lateinit var applicationContext: Context
  private val openDocuments = ConcurrentHashMap<String, PDDocument>()
  private val openDocumentPaths = ConcurrentHashMap<String, String>()
  private val pdfiumDocuments = ConcurrentHashMap<String, PdfiumDocument>()
  private val pdfiumDocumentPaths = ConcurrentHashMap<String, String>()
  // Lab-only role custody: a generic PDFium session is never an Owner-verified role.
  private val labVerifiedRoles = ConcurrentHashMap<String, LabL1MayJuneDualPdfOracle.Role>()
  private val labVerifiedReceipts = ConcurrentHashMap<String, LabL1VerifiedPdfSnapshot.Expected>()
  // Native-only bounded latest page per role; never accept caller-supplied probe maps.
  private val labNativePageTokens = ConcurrentHashMap<String, Map<String, Any>>()
  private val labNativePageEpochs = ConcurrentHashMap<String, Long>()

  private val diagnosticFileName = "flutter_pdf_text_last_diagnostic.txt"
  private val cloud500LabLogFileName = "issue13_cloud500_diag_native.log"
  private lateinit var pdfiumCore: PdfiumCore

  override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
    applicationContext = flutterPluginBinding.applicationContext
    val channel = MethodChannel(flutterPluginBinding.binaryMessenger, "pdf_text")
    channel.setMethodCallHandler(this)
    PDFBoxResourceLoader.init(applicationContext)
    pdfiumCore = PdfiumCore(applicationContext)
  }

  override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
    thread (start = true) {
      when (call.method) {
          "initDoc" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            val password = args["password"] as String
            initDoc(result, path, password)
          }
          "openDocSession" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            val password = args["password"] as String
            openDocSession(result, path, password)
          }
          "getDocSessionPageText" -> {
            val args = call.arguments as Map<*, *>
            val sessionId = args["sessionId"] as String
            val pageNumber = args["number"] as Int
            getDocSessionPageText(result, sessionId, pageNumber)
          }
          "closeDocSession" -> {
            val args = call.arguments as Map<*, *>
            val sessionId = args["sessionId"] as String
            closeDocSession(result, sessionId)
          }
          "getLastDiagnostic" -> {
            getLastDiagnostic(result)
          }
          "clearLastDiagnostic" -> {
            clearLastDiagnostic(result)
          }
          "startPdfiumCandidateWorker" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            val candidatesJson = args["candidatesJson"] as String
            val sourceSha256 = args["sourceSha256"] as String
            val sourceBytes = (args["sourceBytes"] as Number).toLong()
            val candidateUniverseSha256 = args["candidateUniverseSha256"] as String
            startPdfiumCandidateWorker(
              result,
              path,
              candidatesJson,
              sourceSha256,
              sourceBytes,
              candidateUniverseSha256
            )
          }
          "getPdfiumCandidateWorkerLiveness" -> {
            val args = call.arguments as Map<*, *>
            val workerPid = (args["workerPid"] as Number).toInt()
            getPdfiumCandidateWorkerLiveness(result, workerPid)
          }
          "startPlatformPdfProbe" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            val resultPath = args["resultPath"] as String
            val requestId = args["requestId"] as String
            val candidate = (args["candidate"] as String?) ?: ""
            startPlatformPdfProbe(
              result, path, resultPath, requestId, candidate,
              args.containsKey("sorted_pdf_path"), args["sorted_pdf_path"]
            )
          }
          "startPdfiumOpenProbe" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            val resultPath = args["resultPath"] as String
            val requestId = args["requestId"] as String
            startPdfiumOpenProbe(result, path, resultPath, requestId)
          }
          "inspectPdfiumOpenProbeProcess" -> {
            val args = call.arguments as Map<*, *>
            val pid = (args["pid"] as Number).toInt()
            inspectPdfiumOpenProbeProcess(result, pid)
          }
          "clearCloud500LabNativeLog" -> {
            clearCloud500LabNativeLog(result)
          }
          "openExternalPdf" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            openExternalPdf(result, path)
          }
          "openPdfiumSession" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            openPdfiumSession(result, path)
          }
          "verifyLabOwnerPdfPair" -> {
            try {
              val args = call.arguments as Map<*, *>
              val verified = LabL1MayJuneOwnerAttestedBytePair.verifyOwnerPairFiles(
                File(args["sortedPath"] as String),
                File(args["drawPath"] as String),
                listOf(applicationContext.filesDir, applicationContext.cacheDir)
              )
              Handler(Looper.getMainLooper()).post {
                result.success(mapOf(
                  "authority" to verified.authority,
                  "sortedBytes" to verified.sortedBytes,
                  "drawBytes" to verified.drawBytes,
                  "sortedSha256" to verified.sortedSha256,
                  "drawSha256" to verified.drawSha256
                ))
              }
            } catch (error: Exception) {
              Handler(Looper.getMainLooper()).post {
                result.error("L1_OWNER_PAIR_HOLD", error.javaClass.simpleName, null)
              }
            }
          }
          "openLabOwnerVerifiedPdfiumSession" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            val role = args["role"] as String
            openLabOwnerVerifiedPdfiumSession(result, path, role)
          }
          "getLabVerifiedPdfiumPageText" -> {
            val args = call.arguments as Map<*, *>
            val sessionId = args["sessionId"] as String
            val roleName = args["role"] as String
            val pageNumber = (args["number"] as Number).toInt()
            val role = when (roleName) {
              "sorted" -> LabL1MayJuneDualPdfOracle.Role.SORTED
              "draw_order" -> LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER
              else -> null
            }
            if (!LabL1RoleSessionGuard.allows(labVerifiedRoles[sessionId], role)) {
              Handler(Looper.getMainLooper()).post {
                result.error("L1_ROLE_SESSION_MISMATCH_HOLD", "Role-bound session required", null)
              }
            } else {
              getPdfiumSessionPageText(result, sessionId, pageNumber)
            }
          }
          "getLabVerifiedPdfiumPageTokens" -> {
            val args = call.arguments as Map<*, *>
            val sessionId = args["sessionId"] as String
            val roleName = args["role"] as String
            val pageNumber = (args["number"] as Number).toInt()
            val role = when (roleName) {
              "sorted" -> LabL1MayJuneDualPdfOracle.Role.SORTED
              "draw_order" -> LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER
              else -> null
            }
            if (!LabL1RoleSessionGuard.allows(labVerifiedRoles[sessionId], role)) {
              Handler(Looper.getMainLooper()).post {
                result.error("L1_ROLE_SESSION_MISMATCH_HOLD", "Role-bound session required", null)
              }
            } else {
              getPdfiumSessionPageText(result, sessionId, pageNumber, true)
            }
          }
          "getLabNativeDualPositiveProbe" -> {
            val args = call.arguments as Map<*, *>
            val candidate = args["candidate"] as? String ?: ""
            val drawId = args["drawSessionId"] as? String ?: ""
            val sortedId = args["sortedSessionId"] as? String ?: ""
            val outcome = LabL1NativeDualProbeBridge.positive(
              candidate, drawId, sortedId, labNativePageTokens,
              labVerifiedRoles, labVerifiedReceipts, pdfiumDocuments.keys
            )
            val response = when (outcome) {
              is LabL1MayJuneDualPdfOracle.Outcome.PositiveCandidate ->
                mapOf("status" to "LAB_DIAGNOSTIC_POSITIVE_CANDIDATE",
                  "candidate" to outcome.candidate,
                  "drawPage" to outcome.drawOrderPage, "sortedPage" to outcome.sortedPage,
                  "authority" to "LAB_DIAGNOSTIC_ONLY")
              else -> mapOf("status" to "HOLD", "authority" to "LAB_DIAGNOSTIC_ONLY")
            }
            Handler(Looper.getMainLooper()).post { result.success(response) }
          }
          "getPdfiumSessionPageText" -> {
            val args = call.arguments as Map<*, *>
            val sessionId = args["sessionId"] as String
            val pageNumber = args["number"] as Int
            // Prevent generic channel reads from bypassing Owner-verified role custody.
            if (!LabL1RoleSessionGuard.allowsGenericRead(labVerifiedRoles[sessionId])) {
              Handler(Looper.getMainLooper()).post {
                result.error("L1_ROLE_SESSION_MISMATCH_HOLD", "Use role-bound lab read", null)
              }
            } else {
              getPdfiumSessionPageText(result, sessionId, pageNumber)
            }
          }
          "closePdfiumSession" -> {
            val args = call.arguments as Map<*, *>
            val sessionId = args["sessionId"] as String
            closePdfiumSession(result, sessionId)
          }
          "markExtractionComplete" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            writeDiagnostic("EXTRACTION_COMPLETE", path)
            Handler(Looper.getMainLooper()).post { result.success(true) }
          }
          "getDocPageText" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            val pageNumber = args["number"] as Int
            val password = args["password"] as String
            getDocPageText(result, path, pageNumber, password)
          }
          "getDocText" -> {
            val args = call.arguments as Map<*, *>
            val path = args["path"] as String
            @Suppress("UNCHECKED_CAST")
            val missingPagesNumbers = args["missingPagesNumbers"] as List<Int>
            val password = args["password"] as String
            getDocText(result, path, missingPagesNumbers, password)
          }
          else -> {
            Handler(Looper.getMainLooper()).post {
              result.notImplemented()
            }
          }
      }
    }
  }

  override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
    openDocuments.values.forEach { doc ->
      try { doc.close() } catch (_: Exception) {}
    }
    openDocuments.clear()
    openDocumentPaths.clear()
    pdfiumDocuments.values.forEach { document ->
      try { document.close() } catch (_: Exception) {}
    }
    pdfiumDocuments.clear()
    pdfiumDocumentPaths.clear()
    labVerifiedRoles.clear()
    labVerifiedReceipts.clear()
    labNativePageTokens.clear()
    labNativePageEpochs.clear()
  }

  /**
    Initializes the PDF document and returns some information into the channel.
   */
  private fun initDoc(result: Result, path: String, password: String) {
    getDoc(result, path, password)?.use { doc ->
      // Getting the length of the PDF document in pages.
      val length = doc.numberOfPages

      val info = doc.documentInformation

      var creationDate: String? = null
      if (info.creationDate != null) {
        creationDate = info.creationDate.time.toString()
      }
      var modificationDate: String? = null
      if (info.modificationDate != null) {
        modificationDate = info.modificationDate.time.toString()
      }
      val data = hashMapOf<String, Any>(
              "length" to length,
              "info" to hashMapOf("author" to info.author,
                      "creationDate" to creationDate,
                      "modificationDate" to modificationDate,
                      "creator" to info.creator, "producer" to info.producer,
                      "keywords" to splitKeywords(info.keywords),
                      "title" to info.title, "subject" to info.subject
              )
      )
      doc.close()
      Handler(Looper.getMainLooper()).post {
        result.success(data)
      }
    }
  }

  /** Opens one temp-file-backed PDFBox document for bounded page iteration. */
  private fun openDocSession(result: Result, path: String, password: String) {
    val doc = getDoc(result, path, password) ?: return
    val sessionId = UUID.randomUUID().toString()
    openDocuments[sessionId] = doc
    openDocumentPaths[sessionId] = path
    writeDiagnostic("SESSION_OPEN", path, pageCount = doc.numberOfPages)
    Handler(Looper.getMainLooper()).post {
      result.success(hashMapOf("sessionId" to sessionId, "length" to doc.numberOfPages))
    }
  }

  /** Reads exactly one page from an already-open document without reloading it. */
  private fun getDocSessionPageText(result: Result, sessionId: String, pageNumber: Int) {
    val doc = openDocuments[sessionId]
    if (doc == null) {
      Handler(Looper.getMainLooper()).post {
        result.error("PDF_SESSION_NOT_FOUND", "PDF session is not available", null)
      }
      return
    }
    if (pageNumber < 1 || pageNumber > doc.numberOfPages) {
      Handler(Looper.getMainLooper()).post {
        result.error("PDF_PAGE_OUT_OF_RANGE", "PDF page is outside document bounds", null)
      }
      return
    }
    val path = openDocumentPaths[sessionId] ?: ""
    writeDiagnostic("PAGE_BEGIN", path, pageNumber, doc.numberOfPages)
    try {
      val stripper = PDFTextStripper()
      stripper.startPage = pageNumber
      stripper.endPage = pageNumber
      val text = stripper.getText(doc)
      writeDiagnostic("PAGE_OK", path, pageNumber, doc.numberOfPages)
      Handler(Looper.getMainLooper()).post { result.success(text) }
    } catch (oom: OutOfMemoryError) {
      writeDiagnostic("PAGE_OOM", path, pageNumber, doc.numberOfPages, oom.javaClass.simpleName)
      val doomed = openDocuments.remove(sessionId)
      openDocumentPaths.remove(sessionId)
      try { doomed?.close() } catch (_: Exception) {}
      Handler(Looper.getMainLooper()).post {
        result.error("PDF_PAGE_OOM", "PDF page extraction exhausted memory", null)
      }
    } catch (e: Exception) {
      writeDiagnostic("PAGE_FAILED", path, pageNumber, doc.numberOfPages, e.javaClass.simpleName)
      Handler(Looper.getMainLooper()).post {
        result.error("PDF_SESSION_PAGE_FAILED", e.message, null)
      }
    }
  }

  /** Closes the bounded native document session even when Dart parsing fails. */
  private fun closeDocSession(result: Result, sessionId: String) {
    val doc = openDocuments.remove(sessionId)
    val path = openDocumentPaths.remove(sessionId) ?: ""
    val pageCount = doc?.numberOfPages ?: 0
    try { doc?.close() } catch (_: Exception) {}
    writeDiagnostic("SESSION_CLOSED", path, pageCount = pageCount)
    Handler(Looper.getMainLooper()).post { result.success(true) }
  }

  private fun clearLastDiagnostic(result: Result) {
    try {
      File(applicationContext.filesDir, diagnosticFileName).delete()
    } catch (_: Throwable) {
      // Best effort only.
    }
    Handler(Looper.getMainLooper()).post { result.success(true) }
  }

  /**
   * Starts a dedicated-process candidate lookup for PDFs that have proven too
   * large for the main Flutter process. The worker receives only a validated
   * local PDF path plus normalized local candidate invoice numbers.
   */
  private fun startPdfiumCandidateWorker(
    result: Result,
    path: String,
    candidatesJson: String,
    sourceSha256: String,
    sourceBytes: Long,
    candidateUniverseSha256: String
  ) {
    try {
      val source = File(path)
      if (!source.isFile) {
        Handler(Looper.getMainLooper()).post {
          result.error("PDFIUM_WORKER_SOURCE_MISSING", "Candidate PDF is missing", null)
        }
        return
      }
      val requestId = UUID.randomUUID().toString()
      val resultDir = File(applicationContext.cacheDir, "pdfium_candidate_worker")
      resultDir.mkdirs()
      val resultFile = File(resultDir, "$requestId.json")
      if (resultFile.exists()) resultFile.delete()
      val intent = Intent(applicationContext, PdfiumCandidateWorkerService::class.java)
        .putExtra(PdfiumCandidateWorkerService.EXTRA_PDF_PATH, source.absolutePath)
        .putExtra(PdfiumCandidateWorkerService.EXTRA_CANDIDATES_JSON, candidatesJson)
        .putExtra(PdfiumCandidateWorkerService.EXTRA_EXPECTED_SOURCE_SHA256, sourceSha256)
        .putExtra(PdfiumCandidateWorkerService.EXTRA_EXPECTED_SOURCE_BYTES, sourceBytes)
        .putExtra(
          PdfiumCandidateWorkerService.EXTRA_EXPECTED_CANDIDATE_UNIVERSE_SHA256,
          candidateUniverseSha256
        )
        .putExtra(PdfiumCandidateWorkerService.EXTRA_RESULT_PATH, resultFile.absolutePath)
        .putExtra(PdfiumCandidateWorkerService.EXTRA_REQUEST_ID, requestId)
      if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
        applicationContext.startForegroundService(intent)
      } else {
        applicationContext.startService(intent)
      }
      Handler(Looper.getMainLooper()).post {
        result.success(
          hashMapOf(
            "requestId" to requestId,
            "resultPath" to resultFile.absolutePath
          )
        )
      }
    } catch (error: Throwable) {
      Handler(Looper.getMainLooper()).post {
        result.error(
          "PDFIUM_WORKER_START_FAILED",
          error.message ?: error.javaClass.simpleName,
          null
        )
      }
    }
  }

  private fun getPdfiumCandidateWorkerLiveness(
    result: Result,
    workerPid: Int
  ) {
    try {
      val manager =
        applicationContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
      val expectedProcess =
        applicationContext.packageName + ":pdfium_candidate_worker"
      val running = manager.runningAppProcesses.orEmpty().firstOrNull {
        it.pid == workerPid && it.processName == expectedProcess
      }
      Handler(Looper.getMainLooper()).post {
        result.success(
          hashMapOf(
            "alive" to (running != null),
            "pid" to (running?.pid ?: workerPid),
            "processName" to (running?.processName ?: expectedProcess),
            "importance" to (running?.importance ?: -1)
          )
        )
      }
    } catch (error: Throwable) {
      Handler(Looper.getMainLooper()).post {
        result.error(
          "PDFIUM_WORKER_LIVENESS_QUERY_FAILED",
          error.message ?: error.javaClass.simpleName,
          null
        )
      }
    }
  }

  /**
   * Opens a PDF through native PDFium instead of materializing PDFBox state on
   * the Java heap. This path is reserved for very large sorted MOF cloud-award
   * PDFs where PDFBox can exhaust the ~256 MB Android heap at document open.
   */
  private fun openPdfiumSession(result: Result, path: String) {
    writeDiagnostic("PDFIUM_OPEN_BEGIN", path)
    appendCloud500LabLog("PDFIUM_SESSION_BEGIN", path)
    val file = File(path)
    var descriptor: ParcelFileDescriptor? = null
    val startedAt = android.os.SystemClock.elapsedRealtime()
    try {
      descriptor = ParcelFileDescriptor.open(
        file,
        ParcelFileDescriptor.MODE_READ_ONLY
      )
      appendCloud500LabLog("PDFIUM_NEW_DOCUMENT_BEGIN", path)
      val document = pdfiumCore.newDocument(descriptor)
      appendCloud500LabLog(
        "PDFIUM_NEW_DOCUMENT_OK",
        path,
        "elapsed_ms=" + (android.os.SystemClock.elapsedRealtime() - startedAt)
      )
      descriptor = null // ownership transferred to PdfDocument
      val pageCount = document.getPageCount()
      if (pageCount <= 0) {
        document.close()
        writeDiagnostic("PDFIUM_OPEN_FAILED", path, error = "EMPTY_DOCUMENT")
        Handler(Looper.getMainLooper()).post {
          result.error("PDFIUM_DOCUMENT_EMPTY", "PDFium document has no pages", null)
        }
        return
      }
      val sessionId = UUID.randomUUID().toString()
      pdfiumDocuments[sessionId] = document
      pdfiumDocumentPaths[sessionId] = path
      writeDiagnostic("PDFIUM_OPEN_OK", path, pageCount = pageCount)
      appendCloud500LabLog(
        "PDFIUM_OPEN_OK",
        path,
        "page_count=$pageCount elapsed_ms=" +
          (android.os.SystemClock.elapsedRealtime() - startedAt)
      )
      Handler(Looper.getMainLooper()).post {
        result.success(hashMapOf("sessionId" to sessionId, "length" to pageCount))
      }
    } catch (oom: OutOfMemoryError) {
      try { descriptor?.close() } catch (_: Exception) {}
      writeDiagnostic("PDFIUM_OPEN_OOM", path, error = oom.javaClass.simpleName)
      appendCloud500LabLog(
        "PDFIUM_OPEN_OOM",
        path,
        "elapsed_ms=" + (android.os.SystemClock.elapsedRealtime() - startedAt) +
          " stack=" + android.util.Log.getStackTraceString(oom)
      )
      Handler(Looper.getMainLooper()).post {
        result.error("PDFIUM_OPEN_OOM", "PDFium open exhausted memory", null)
      }
    } catch (e: Exception) {
      try { descriptor?.close() } catch (_: Exception) {}
      writeDiagnostic("PDFIUM_OPEN_FAILED", path, error = e.javaClass.simpleName)
      appendCloud500LabLog(
        "PDFIUM_OPEN_FAILED",
        path,
        "elapsed_ms=" + (android.os.SystemClock.elapsedRealtime() - startedAt) +
          " stack=" + android.util.Log.getStackTraceString(e)
      )
      Handler(Looper.getMainLooper()).post {
        result.error("PDFIUM_OPEN_FAILED", e.message, null)
      }
    }
  }

  /**
   * Lab-only explicit Owner-attested 115-05-06 PDFium handoff.
   * Copy/hash/fsync/unlink an app-private snapshot; duplicate its SAME opened
   * read-only FD into Pdfium. The mutable caller pathname is never re-opened
   * after verification. Legacy openPdfiumSession is intentionally unchanged.
   */
  private fun openLabOwnerVerifiedPdfiumSession(
    result: Result, path: String, roleName: String
  ) {
    val role = when (roleName) {
      "sorted" -> LabL1MayJuneDualPdfOracle.Role.SORTED
      "draw_order" -> LabL1MayJuneDualPdfOracle.Role.DRAW_ORDER
      else -> {
        Handler(Looper.getMainLooper()).post {
          result.error("L1_OWNER_VERIFIED_ROLE_INVALID", "Invalid diagnostic role", null)
        }
        return
      }
    }
    var descriptor: ParcelFileDescriptor? = null
    var document: PdfiumDocument? = null
    var verifiedReceipt: LabL1VerifiedPdfSnapshot.Expected? = null
    try {
      LabL1VerifiedPdfSnapshot.openOwner(
        File(path), applicationContext.filesDir, applicationContext.cacheDir, role
      ).use { snapshot ->
        verifiedReceipt = LabL1VerifiedPdfSnapshot.Expected(snapshot.role, snapshot.bytes, snapshot.sha256)
        // dup refers to the unlinked, SHA-verified inode. NO second path open.
        val duplicated = ParcelFileDescriptor.dup(snapshot.readOnlyFile.fd)
        descriptor = duplicated
        document = pdfiumCore.newDocument(duplicated)
        descriptor = null // ownership transferred to Pdfium document
      }
      val opened = document
        ?: throw IllegalStateException("L1_OWNER_PDFIUM_DOCUMENT_MISSING")
      val pages = opened.getPageCount()
      // Hash-matched Owner bytes are not enough when native PDFium reports
      // an impossible page count. Never register a verified-role session.
      if (pages != LabL1MayJuneOwnerAttestedBytePair.expectedPageCount) {
        throw IllegalStateException("L1_OWNER_PDFIUM_PAGE_COUNT_MISMATCH_HOLD")
      }
      val sessionId = UUID.randomUUID().toString()
      val receipt = verifiedReceipt
        ?: throw IllegalStateException("L1_SESSION_SNAPSHOT_RECEIPT_MISSING_HOLD")
      // Commit all custody maps atomically; reject duplicate role/session replay.
      LabL1NativeSessionAdmission.register(
        sessionId, role, receipt, opened,
        pdfiumDocuments, pdfiumDocumentPaths, labVerifiedRoles, labVerifiedReceipts
      )
      Handler(Looper.getMainLooper()).post {
        result.success(hashMapOf(
          "sessionId" to sessionId,
          "length" to pages,
          "role" to roleName,
          "authority" to "LAB_OWNER_ATTESTED_BYTES_ONLY"
        ))
      }
      document = null
    } catch (error: Throwable) {
      try { descriptor?.close() } catch (_: Exception) {}
      try { document?.close() } catch (_: Exception) {}
      // No exception message/path/financial content is exposed to Flutter.
      Handler(Looper.getMainLooper()).post {
        result.error("L1_OWNER_VERIFIED_OPEN_HOLD", error.javaClass.simpleName, null)
      }
    }
  }

  /** Reads one arbitrary 1-based page from a native PDFium document session. */
  private fun getPdfiumSessionPageText(
    result: Result,
    sessionId: String,
    pageNumber: Int,
    structuredTokens: Boolean = false
  ) {
    // Admission owns epoch/session/page-count failure handling. Each reject
    // completes exactly one MethodChannel error instead of escaping the worker.
    // Verified role failures retire native custody before returning HOLD.
    val roleBoundAtAdmission = labVerifiedRoles.containsKey(sessionId)
    val admitted = LabL1NativePageReadAdmission.admit(
      sessionId, pageNumber, structuredTokens,
      roleBoundAtAdmission, pdfiumDocuments,
      labNativePageTokens, labNativePageEpochs
    ) { it.getPageCount() }
    val ready = when (admitted) {
      is LabL1NativePageReadAdmission.Outcome.Ready -> admitted
      is LabL1NativePageReadAdmission.Outcome.Hold -> {
        if (admitted.retire) invalidateFailedLabPdfiumSession(sessionId)
        Handler(Looper.getMainLooper()).post {
          result.error(admitted.code, "PDFium page admission rejected", null)
        }
        return
      }
    }
    val document = ready.document
    val pageCount = ready.pageCount
    val readEpoch = ready.epoch
    val path = pdfiumDocumentPaths[sessionId] ?: ""
    writeDiagnostic("PDFIUM_PAGE_BEGIN", path, pageNumber, pageCount)
    val pageStartedAt = android.os.SystemClock.elapsedRealtime()
    appendCloud500LabLog(
      "PDFIUM_PAGE_BEGIN",
      path,
      "page=$pageNumber/$pageCount session=$sessionId"
    )
    try {
      val page = document.openPage(pageNumber - 1)
        ?: throw IllegalStateException("PDFIUM_PAGE_OPEN_NULL")
      appendCloud500LabLog(
        "PDFIUM_PAGE_OPEN_OK",
        path,
        "page=$pageNumber elapsed_ms=" +
          (android.os.SystemClock.elapsedRealtime() - pageStartedAt)
      )
      page.use {
        val textPage = page.openTextPage()
          ?: throw IllegalStateException("PDFIUM_TEXT_PAGE_OPEN_NULL")
        textPage.use {
          val count = textPage.textPageCountChars()
          val text = if (count <= 0) "" else textPage.textPageGetText(0, count).orEmpty()
          // A blank verified extraction is never a valid diagnostic probe.
          if (!LabL1RoleSessionGuard.allowsExtractedPage(labVerifiedRoles[sessionId], text)) {
            throw IllegalStateException("L1_ROLE_PAGE_EXTRACTION_EMPTY_HOLD")
          }
          writeDiagnostic("PDFIUM_PAGE_OK", path, pageNumber, pageCount)
          appendCloud500LabLog(
            "PDFIUM_PAGE_TEXT_OK",
            path,
            "page=$pageNumber chars=$count elapsed_ms=" +
              (android.os.SystemClock.elapsedRealtime() - pageStartedAt)
          )
          // Only the native PDFium text page may supply lab diagnostic tokens.
          val response: Any = if (structuredTokens) {
            LabL1PdfiumTokenResponse.fromVerifiedPage(
              sessionId, labVerifiedRoles[sessionId], pageNumber, pageCount, text,
              labVerifiedReceipts[sessionId]
                ?: throw IllegalStateException("L1_SESSION_SNAPSHOT_RECEIPT_MISSING_HOLD")
            )
          } else text
          if (structuredTokens) {
            @Suppress("UNCHECKED_CAST")
            if (!LabL1NativePageCacheGuard.publishIfCurrent(
                sessionId, readEpoch ?: -1L, response as Map<String, Any>,
                labNativePageTokens, labNativePageEpochs, pdfiumDocuments.keys
              )) throw IllegalStateException("L1_STALE_NATIVE_PAGE_READ_HOLD")
          }
          Handler(Looper.getMainLooper()).post {
            // Fail closed if the queued response outlives its session or read epoch.
            if (LabL1NativePageCacheGuard.mayDeliver(
                sessionId, readEpoch, roleBoundAtAdmission,
                labNativePageEpochs, pdfiumDocuments.keys, labVerifiedRoles.keys
              )) result.success(response)
            else result.error("L1_STALE_NATIVE_PAGE_READ_HOLD", "PDFium session changed before delivery", null)
          }
        }
      }
    } catch (oom: OutOfMemoryError) {
      invalidateFailedLabPdfiumSession(sessionId)
      writeDiagnostic("PDFIUM_PAGE_OOM", path, pageNumber, pageCount, oom.javaClass.simpleName)
      appendCloud500LabLog(
        "PDFIUM_PAGE_OOM",
        path,
        "page=$pageNumber stack=" + android.util.Log.getStackTraceString(oom)
      )
      Handler(Looper.getMainLooper()).post {
        result.error("PDFIUM_PAGE_OOM", "PDFium page extraction exhausted memory", null)
      }
    } catch (e: Exception) {
      invalidateFailedLabPdfiumSession(sessionId)
      writeDiagnostic("PDFIUM_PAGE_FAILED", path, pageNumber, pageCount, e.javaClass.simpleName)
      appendCloud500LabLog(
        "PDFIUM_PAGE_FAILED",
        path,
        "page=$pageNumber stack=" + android.util.Log.getStackTraceString(e)
      )
      Handler(Looper.getMainLooper()).post {
        result.error("PDFIUM_PAGE_FAILED", e.message, null)
      }
    }
  }

  /** A failed role-bound extraction permanently retires its native session. */
  private fun invalidateFailedLabPdfiumSession(sessionId: String) {
    LabL1NativePageCacheGuard.retire(sessionId, labNativePageTokens, labNativePageEpochs)
    labVerifiedReceipts.remove(sessionId)
    if (labVerifiedRoles.remove(sessionId) == null) return
    pdfiumDocumentPaths.remove(sessionId)
    val failed = pdfiumDocuments.remove(sessionId)
    try { failed?.close() } catch (_: Exception) {}
  }

  private fun closePdfiumSession(result: Result, sessionId: String) {
    val document = pdfiumDocuments.remove(sessionId)
    val path = pdfiumDocumentPaths.remove(sessionId) ?: ""
    labVerifiedRoles.remove(sessionId)
    labVerifiedReceipts.remove(sessionId)
    LabL1NativePageCacheGuard.retire(sessionId, labNativePageTokens, labNativePageEpochs)
    val pageCount = try { document?.getPageCount() ?: 0 } catch (_: Exception) { 0 }
    try { document?.close() } catch (_: Exception) {}
    writeDiagnostic("PDFIUM_SESSION_CLOSED", path, pageCount = pageCount)
    appendCloud500LabLog(
      "PDFIUM_SESSION_CLOSED",
      path,
      "page_count=$pageCount session=$sessionId"
    )
    Handler(Looper.getMainLooper()).post { result.success(true) }
  }

  private fun startPlatformPdfProbe(
    result: Result,
    path: String,
    resultPath: String,
    requestId: String,
    candidate: String,
    hasSortedPath: Boolean,
    sortedPathArgument: Any?
  ) {
    try {
      // Admit V5 at the channel before creating or dispatching an Intent.
      // The isolated service independently rechecks marker and source custody.
      val gapCandidate = LabL1SepOctGapDispatch.parse(candidate)
      val sepOct = if (gapCandidate == null) LabL1SepOctDualDispatch.parse(candidate) else null
      val sortedPath = if (gapCandidate != null) {
        check(!hasSortedPath) { "L1_SEP_OCT_GAP_SINGLE_SOURCE_HOLD" }
        LabL1SepOctGapDispatch.admit(applicationContext.filesDir,
          applicationContext.cacheDir, path, resultPath, requestId, gapCandidate)
        null
      } else if (sepOct != null) {
        val supplied = sortedPathArgument as? String
        check(hasSortedPath && !supplied.isNullOrBlank()) {
          "L1_SEP_OCT_SOURCE_PATH_HOLD"
        }
        LabL1SepOctDualDispatch.admit(
          applicationContext.filesDir, applicationContext.cacheDir,
          path, supplied, resultPath, requestId, sepOct)
        supplied
      } else {
        LabL1MayJuneDualDispatch.admitChannel(
          applicationContext.filesDir, path, resultPath, requestId, candidate,
          hasSortedPath, sortedPathArgument
        )
      }
      val intent = Intent(applicationContext, PlatformPdfProbeService::class.java)
        .putExtra(PlatformPdfProbeService.EXTRA_PDF_PATH, path)
        .putExtra(PlatformPdfProbeService.EXTRA_RESULT_PATH, resultPath)
        .putExtra(PlatformPdfProbeService.EXTRA_REQUEST_ID, requestId)
        .putExtra(PlatformPdfProbeService.EXTRA_CANDIDATE, candidate)
      if (sortedPath != null) {
        intent.putExtra(PlatformPdfProbeService.EXTRA_SORTED_PDF_PATH, sortedPath)
      }
      applicationContext.startService(intent)
      appendCloud500LabLog(
        "PLATFORM_PDF_PROBE_DISPATCHED",
        path,
        "request=$requestId candidate=$candidate result=$resultPath"
      )
      Handler(Looper.getMainLooper()).post { result.success(true) }
    } catch (error: Throwable) {
      appendCloud500LabLog(
        "PLATFORM_PDF_PROBE_DISPATCH_FAILED",
        path,
        android.util.Log.getStackTraceString(error)
      )
      Handler(Looper.getMainLooper()).post {
        result.error(
          "LAB_PLATFORM_PDF_PROBE_DISPATCH_FAILED",
          error.message ?: error.javaClass.simpleName,
          null
        )
      }
    }
  }

  private fun startPdfiumOpenProbe(
    result: Result,
    path: String,
    resultPath: String,
    requestId: String
  ) {
    try {
      val intent = Intent(applicationContext, PdfiumOpenProbeService::class.java)
        .putExtra(PdfiumOpenProbeService.EXTRA_PDF_PATH, path)
        .putExtra(PdfiumOpenProbeService.EXTRA_RESULT_PATH, resultPath)
        .putExtra(PdfiumOpenProbeService.EXTRA_REQUEST_ID, requestId)
      applicationContext.startService(intent)
      appendCloud500LabLog(
        "PDFIUM_OPEN_PROBE_DISPATCHED",
        path,
        "request=$requestId result=$resultPath"
      )
      Handler(Looper.getMainLooper()).post { result.success(true) }
    } catch (error: Throwable) {
      appendCloud500LabLog(
        "PDFIUM_OPEN_PROBE_DISPATCH_FAILED",
        path,
        android.util.Log.getStackTraceString(error)
      )
      Handler(Looper.getMainLooper()).post {
        result.error(
          "LAB_OPEN_PROBE_DISPATCH_FAILED",
          error.message ?: error.javaClass.simpleName,
          null
        )
      }
    }
  }

  private fun inspectPdfiumOpenProbeProcess(result: Result, pid: Int) {
    try {
      val manager =
        applicationContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
      val running = manager.runningAppProcesses?.any { it.pid == pid } == true
      val payload = mutableMapOf<String, Any?>(
        "pid" to pid,
        "running" to running,
        "sdk" to android.os.Build.VERSION.SDK_INT
      )
      if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.R) {
        val exit = manager
          .getHistoricalProcessExitReasons(applicationContext.packageName, pid, 8)
          .firstOrNull { it.pid == pid }
        if (exit != null) {
          payload["process_name"] = exit.processName
          payload["reason"] = exit.reason
          payload["status"] = exit.status
          payload["importance"] = exit.importance
          payload["pss"] = exit.pss
          payload["rss"] = exit.rss
          payload["timestamp_ms"] = exit.timestamp
          payload["description"] = exit.description
        }
      }
      appendCloud500LabLog(
        "PDFIUM_OPEN_PROBE_PROCESS_INSPECT",
        detail = payload.entries.joinToString(" ") { "${it.key}=${it.value}" }
      )
      Handler(Looper.getMainLooper()).post { result.success(payload) }
    } catch (error: Throwable) {
      Handler(Looper.getMainLooper()).post {
        result.error(
          "LAB_OPEN_PROBE_INSPECT_FAILED",
          error.message ?: error.javaClass.simpleName,
          null
        )
      }
    }
  }

  private fun clearCloud500LabNativeLog(result: Result) {
    try {
      File(applicationContext.filesDir, cloud500LabLogFileName).delete()
      Handler(Looper.getMainLooper()).post { result.success(true) }
    } catch (error: Throwable) {
      Handler(Looper.getMainLooper()).post {
        result.error("LAB_LOG_CLEAR_FAILED", error.message, null)
      }
    }
  }

  private fun appendCloud500LabLog(
    event: String,
    path: String = "",
    detail: String = ""
  ) {
    try {
      val runtime = Runtime.getRuntime()
      val usedHeap = runtime.totalMemory() - runtime.freeMemory()
      val source = if (path.isBlank()) null else File(path)
      val line = buildString {
        append(System.currentTimeMillis())
        append(" event=").append(event)
        append(" pid=").append(android.os.Process.myPid())
        append(" thread=").append(Thread.currentThread().name)
        append(" file_bytes=").append(source?.takeIf { it.exists() }?.length() ?: 0L)
        append(" heap_used=").append(usedHeap)
        append(" heap_total=").append(runtime.totalMemory())
        append(" heap_max=").append(runtime.maxMemory())
        if (detail.isNotBlank()) {
          append(" detail=").append(detail.replace("\n", "\\n"))
        }
        append("\n")
      }
      val logFile = File(applicationContext.filesDir, cloud500LabLogFileName)
      FileOutputStream(logFile, true).use { output ->
        output.write(line.toByteArray(Charsets.UTF_8))
        output.flush()
        output.fd.sync()
      }
    } catch (_: Throwable) {
      // Lab diagnostics are best effort and must not hide the primary result.
    }
  }

  private fun openExternalPdf(result: Result, path: String) {
    try {
      val file = File(path)
      if (!file.isFile) {
        Handler(Looper.getMainLooper()).post {
          result.error("LAB_PDF_FILE_MISSING", "PDF file is missing", null)
        }
        return
      }
      appendCloud500LabLog("EXTERNAL_VIEW_BEGIN", path)
      val uri = FileProvider.getUriForFile(
        applicationContext,
        applicationContext.packageName + ".cloud500diag.fileprovider",
        file
      )
      val intent = Intent(Intent.ACTION_VIEW)
        .setDataAndType(uri, "application/pdf")
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
      applicationContext.startActivity(intent)
      appendCloud500LabLog("EXTERNAL_VIEW_DISPATCHED", path, "uri=$uri")
      Handler(Looper.getMainLooper()).post { result.success(true) }
    } catch (error: Throwable) {
      appendCloud500LabLog(
        "EXTERNAL_VIEW_FAILED",
        path,
        android.util.Log.getStackTraceString(error)
      )
      Handler(Looper.getMainLooper()).post {
        result.error(
          "LAB_EXTERNAL_VIEW_FAILED",
          error.message ?: error.javaClass.simpleName,
          null
        )
      }
    }
  }

  private fun getLastDiagnostic(result: Result) {
    val file = File(applicationContext.filesDir, diagnosticFileName)
    if (!file.exists()) {
      Handler(Looper.getMainLooper()).post { result.success(null) }
      return
    }
    val values = hashMapOf<String, Any>()
    file.readLines().forEach { line ->
      val separator = line.indexOf('=')
      if (separator <= 0) return@forEach
      val key = line.substring(0, separator)
      val value = line.substring(separator + 1)
      values[key] = value.toLongOrNull() ?: value
    }
    Handler(Looper.getMainLooper()).post { result.success(values) }
  }

  private fun writeDiagnostic(
    stage: String,
    path: String,
    pageNumber: Int = 0,
    pageCount: Int = 0,
    error: String = ""
  ) {
    try {
      val runtime = Runtime.getRuntime()
      val usedHeap = runtime.totalMemory() - runtime.freeMemory()
      val source = if (path.isBlank()) null else File(path)
      val payload = listOf(
        "stage=$stage",
        "timestamp_ms=${System.currentTimeMillis()}",
        "page_number=$pageNumber",
        "page_count=$pageCount",
        "file_bytes=${source?.takeIf { it.exists() }?.length() ?: 0L}",
        "heap_used_bytes=$usedHeap",
        "heap_total_bytes=${runtime.totalMemory()}",
        "heap_max_bytes=${runtime.maxMemory()}",
        "error=$error"
      ).joinToString("\n") + "\n"
      val target = File(applicationContext.filesDir, diagnosticFileName)
      val temp = File(applicationContext.filesDir, diagnosticFileName + ".tmp")
      temp.writeText(payload)
      if (!temp.renameTo(target)) {
        target.writeText(payload)
        temp.delete()
      }
    } catch (_: Throwable) {
      // Diagnostics are best effort and must never become the failure source.
    }
  }

  /**
   * Splits a string of keywords into a list of strings.
   */
  private fun splitKeywords(keywordsString: String?): List<String>? {
    if (keywordsString == null) {
      return null
    }
    val keywords = keywordsString.split(",").toMutableList()
    for (i in keywords.indices) {
      var keyword = keywords[i]
      keyword = keyword.dropWhile { it == ' ' }
      keyword = keyword.dropLastWhile { it == ' ' }
      keywords[i] = keyword
    }
    return keywords
  }

  /**
    Gets the text  of a document page, given its number.
   */
  private fun getDocPageText(result: Result, path: String, pageNumber: Int, password: String) {
    getDoc(result, path, password)?.use { doc ->
      val stripper = PDFTextStripper();
      stripper.startPage = pageNumber
      stripper.endPage = pageNumber
      val text = stripper.getText(doc)
      doc.close()
      Handler(Looper.getMainLooper()).post {
        result.success(text)
      }
    }
  }

  /**
  Gets the text of the entire document.
  In order to improve the performance, it only retrieves the pages that are currently missing.
   */
  private fun getDocText(result: Result, path: String, missingPagesNumbers: List<Int>, password: String) {
    getDoc(result, path, password)?.use { doc ->
      val missingPagesTexts = arrayListOf<String>()
      val stripper = PDFTextStripper();
      missingPagesNumbers.forEach {
        stripper.startPage = it
        stripper.endPage = it
        missingPagesTexts.add(stripper.getText(doc))
      }
      doc.close()
      Handler(Looper.getMainLooper()).post {
        result.success(missingPagesTexts)
      }
    }
  }

  /**
  Gets a PDF document, given its path.
   */
  private fun getDoc(result: Result, path: String, password: String = ""): PDDocument? {
    writeDiagnostic("OPEN_BEGIN", path)
    return try {
      val memoryUsageSetting = MemoryUsageSetting.setupTempFileOnly()
        .setTempDir(applicationContext.cacheDir)
      val doc = PDDocument.load(File(path), password, memoryUsageSetting)
      writeDiagnostic("OPEN_OK", path, pageCount = doc.numberOfPages)
      doc
    } catch (oom: OutOfMemoryError) {
      writeDiagnostic("OPEN_OOM", path, error = oom.javaClass.simpleName)
      Handler(Looper.getMainLooper()).post {
        result.error("PDF_OPEN_OOM", "PDF open exhausted memory", null)
      }
      null
    } catch (e: Exception) {
      writeDiagnostic("OPEN_FAILED", path, error = e.javaClass.simpleName)
      Handler(Looper.getMainLooper()).post {
        result.error("INVALID_PATH",
                "File path or password (in case of encrypted document) is invalid",
                null)
      }
      null
    }
  }
}
