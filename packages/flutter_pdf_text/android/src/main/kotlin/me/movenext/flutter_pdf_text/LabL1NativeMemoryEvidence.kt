package me.movenext.flutter_pdf_text

/**
 * Lab-only resource evidence for the isolated platform PDF worker.
 * PSS and RSS are kB samples, never proof of a native process exit.
 * Missing or malformed metrics must stay UNKNOWN, not zero or PASS.
 */
internal object LabL1NativeMemoryEvidence {
  private val vmRssPattern = Regex("""^VmRSS:\s*([0-9]+)\s+kB\s*$""")

  fun rssKbFromProcStatus(status: String): Long? {
    for (line in status.lineSequence()) {
      if (!line.startsWith("VmRSS:")) continue
      val value = vmRssPattern.matchEntire(line)?.groupValues?.get(1)
        ?.toLongOrNull()
      return value?.takeIf { it > 0L }
    }
    return null
  }

  /** Only read attempts, elapsed monotonic time and a diagnostic outcome.
   * Unknown or out-of-budget values are never converted into zero or PASS.
   */
  fun dualSessionDetail(drawAttempts: Int, sortedAttempts: Int,
                        elapsedMs: Long, positive: Boolean): String {
    val draw = drawAttempts.takeIf { it in 0..1 }?.toString() ?: "UNKNOWN"
    val sorted = sortedAttempts.takeIf {
      it in 0..LabL1MayJuneSortedSearch.maxPagesRead
    }?.toString() ?: "UNKNOWN"
    val elapsed = elapsedMs.takeIf { it >= 0L }?.toString() ?: "UNKNOWN"
    val label = if (positive && drawAttempts == 1 &&
      sortedAttempts in 1..LabL1MayJuneSortedSearch.maxPagesRead &&
      elapsedMs >= 0L) "DIAGNOSTIC_POSITIVE" else "HOLD"
    return "draw_read_attempts=$draw sorted_read_attempts=$sorted " +
      "session_elapsed_ms=$elapsed outcome=$label global_not_win=HOLD"
  }

  fun format(pssKb: Int?, rssKb: Long?): String {
    val pss = pssKb?.takeIf { it > 0 }?.toString() ?: "UNKNOWN"
    val rss = rssKb?.takeIf { it > 0L }?.toString() ?: "UNKNOWN"
    return "native_pss_kb=$pss native_rss_kb=$rss native_process_exit=UNKNOWN"
  }
}
