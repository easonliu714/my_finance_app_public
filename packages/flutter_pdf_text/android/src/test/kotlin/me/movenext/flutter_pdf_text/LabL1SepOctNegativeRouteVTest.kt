package me.movenext.flutter_pdf_text

import java.io.File
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

/** Independently confirms exact existing B binary traversal vs draw early miss.
 * Fixtures must be bound to separately verified official PDF extraction.
 * Host text only: not Android renderer or global negative classification.
 */
class LabL1SepOctNegativeRouteVTest {
  private val id = LabL1PeriodSourceIdentity
  private val sorted = id.requireSepOctPinned(id.sepOctPeriod,id.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val draw = id.requireSepOctPinned(id.sepOctPeriod,id.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val negative = "EJ00000471"
  private val trace = listOf(43500,21750,10875,5437,2718,1359,679,339,169,84,42,21,10,5,2,1)

  private fun fixture():File {
    val path=System.getenv("LAB_C500_NEGATIVE_FIXTURE_DIR")
    assumeTrue("exact source-bound host fixture needed",path!=null)
    return File(path!!)
  }

  @Test fun negativeActuallyTraversesSortedPagesAndTerminatesOnInteriorGap() {
    val root=fixture()
    val visited=mutableListOf<Int>()
    val result=LabL1MayJuneSortedSearch.findSepOct(negative,87000,sorted){p->
      visited.add(p)
      File(root,"sorted-$p.txt").readText()
    }
    assertNull(result)
    assertEquals(trace,visited)
    val tokens=LabL1MayJuneDrawPage.extract(File(root,"sorted-1.txt").readText())
    assertEquals(50,tokens.size)
    assertEquals(50,tokens.toSet().size)
    assertTrue(tokens.zipWithNext().all{(a,b)->a<b})
    val i=tokens.indexOfFirst{it>negative}
    assertTrue(i>0)
    assertEquals("EJ00000470",tokens[i-1])
    assertEquals("EJ00002358",tokens[i])
    assertFalse(negative in tokens)
  }

  @Test fun negativeDualPositiveDrawEarlyMissIsNotSortedEvidence() {
    val root=fixture()
    var reads=0
    val req=LabL1SepOctDualDispatch.Request(negative,1)
    val error=assertThrows(IllegalStateException::class.java){
      LabL1SepOctPositiveCollector.collect(req,draw,sorted,87000,87000,
        {p-> reads++; File(root,"draw-$p.txt").readText()},
        {error("sorted must not read after dual-positive draw miss")})
    }
    assertEquals(1,reads)
    assertEquals("L1_SEP_OCT_POSITIVE_MISS_HOLD",error.message)
  }

  @Test fun wrongSourceOrCountCannotReadAndMalformedPageCannotBecomeMiss() {
    var reads=0
    for((pin,count) in listOf(draw to 87000,sorted.copy(sha256=draw.sha256) to 87000,sorted to 77000)){
      assertThrows(IllegalStateException::class.java){
        LabL1MayJuneSortedSearch.findSepOct(negative,count,pin){reads++;""}
      }
    }
    assertEquals(0,reads)
    val root=fixture()
    for(bad in listOf("EJ00000470", "EJ00000470\nEJ00002358",
        LabL1MayJuneDrawPage.extract(File(root,"sorted-1.txt").readText()).reversed().joinToString("\n"))) {
      assertThrows(IllegalStateException::class.java){
        LabL1MayJuneSortedSearch.findSepOct(negative,87000,sorted){bad}
      }
    }
  }
}
