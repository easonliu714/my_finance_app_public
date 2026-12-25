package me.movenext.flutter_pdf_text

/**
 * Lab-only period and tier authority for an already byte-pinned official PDF.
 * Discovering a publication URL never promotes it to a pinned source.
 */
internal object LabL1PeriodSourceIdentity {
  const val julyAugustPeriod = "115-07-08"
  const val mayJunePeriod = "115-05-06"
  const val cloud500Tier = "cloud-500"
  const val parserVersion = "pdf-renderer-l1-v1"

  data class Pinned(
    val period: String,
    val tier: String,
    val bytes: Long,
    val sha256: String,
    val parserVersion: String
  ) {
    /** Storage keys cannot be reused between different periods or sources. */
    fun storageNamespace(): String =
      listOf(period, tier, sha256, parserVersion).joinToString("_")
  }

  // Independent 115-09-10 fixed official role descriptor. Legacy callers
  // cannot receive or accidentally use a new-period identity.
  enum class SepOctRole { SORTED, DRAW_ORDER }
  const val sepOctPeriod = "115-09-10"
  const val sepOctDescriptorVersion = "cloud500-source-v1"

  data class SepOctPinned internal constructor(
    val period: String,
    val tier: String,
    val role: SepOctRole,
    val publicationDate: String,
    val url: String,
    val bytes: Long,
    val sha256: String,
    val pageCount: Int,
    val officialGroupCount: Int,
    val descriptorVersion: String
  ) {
    fun storageNamespace(): String =
      listOf(period, tier, role.name, sha256, descriptorVersion).joinToString("_")
  }

  fun requireSepOctPinned(
    period: String,
    tier: String,
    role: SepOctRole
  ): SepOctPinned {
    if (period != sepOctPeriod || tier != cloud500Tier) {
      throw IllegalStateException("L1_SEP_OCT_SOURCE_SCOPE_UNSUPPORTED")
    }
    val (url, bytes, sha) = when (role) {
      SepOctRole.SORTED -> Triple(
        "https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_sorted_AI_D.pdf",
        135200171L, "bd589630a028fd2f988e1511b2dc89c4abe1baa33c4a92035a9b2b819d4b4005"
      )
      SepOctRole.DRAW_ORDER -> Triple(
        "https://invoice.etax.nat.gov.tw/pdf/20260910_20261125134647_AI_D.pdf",
        165808376L, "fbc8370ca0fad3341680a1f567c11d6cbf174d8e338c6bcb6205b56aa1ce24e1"
      )
    }
    return SepOctPinned(
      sepOctPeriod, cloud500Tier, role, "2026-11-25", url, bytes, sha,
      87000, 4350000, sepOctDescriptorVersion
    )
  }

  fun requirePinned(
    period: String,
    tier: String,
    observedSha256: String? = null
  ): Pinned {
    if (tier != cloud500Tier) {
      throw IllegalStateException("L1_SOURCE_TIER_UNSUPPORTED")
    }
    // May-June official sorted PDF URI has been discovered, but its exact
    // bytes and SHA-256 have NOT been independently obtained or pinned.
    // Never substitute the July-August source or its durable cursor.
    if (period == mayJunePeriod) {
      throw IllegalStateException("L1_PERIOD_SOURCE_UNPINNED")
    }
    if (period != julyAugustPeriod) {
      throw IllegalStateException("L1_SOURCE_PERIOD_UNSUPPORTED")
    }
    val pinned = Pinned(
      period = julyAugustPeriod,
      tier = cloud500Tier,
      bytes = LabOfficialPdfPreflight.OFFICIAL_BYTES,
      sha256 = LabOfficialPdfPreflight.OFFICIAL_SHA256,
      parserVersion = parserVersion
    )
    if (observedSha256 != null && observedSha256 != pinned.sha256) {
      throw IllegalStateException("L1_PERIOD_SOURCE_SHA_MISMATCH")
    }
    return pinned
  }
}
