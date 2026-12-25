package me.movenext.flutter_pdf_text

import java.io.File
import org.junit.Assert.*
import org.junit.Assume.assumeTrue
import org.junit.Test

class LabL1SepOctSortedGapSearchVTest {
  private val id = LabL1PeriodSourceIdentity
  private val sorted = id.requireSepOctPinned(id.sepOctPeriod,id.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.SORTED)
  private val draw = id.requireSepOctPinned(id.sepOctPeriod,id.cloud500Tier,LabL1PeriodSourceIdentity.SepOctRole.DRAW_ORDER)
  private val candidate = "EJ00000471"
  private val trace = listOf(43500,21750,10875,5437,2718,1359,679,339,169,84,42,21,10,5,2,1)
  private fun fixture():File {
    val path=System.getenv("LAB_C500_NEGATIVE_FIXTURE_DIR")
    assumeTrue("exact source-bound host fixture needed",path!=null)
    return File(path!!)
  }

  @Test fun actualGapReturnsEveryExactPageTokenAndImmutableAdjacentWitness() {
    val root=fixture()
    val visited=mutableListOf<Int>()
    val result=LabL1SepOctSortedGapSearch.find(candidate,87000,sorted){p->
      visited.add(p)
      File(root,"sorted-$p.txt").readText()
    }
    assertEquals(trace,visited)
    assertEquals(sorted,result.source)
    assertEquals(candidate,result.candidate)
    assertEquals(1,result.page)
    assertEquals(16,result.reads)
    val exact=LabL1MayJuneDrawPage.extract(File(root,"sorted-1.txt").readText())
    assertEquals(exact,result.tokens)
    val i=exact.indexOfFirst{it>candidate}
    assertEquals(1,i)
    assertEquals(exact[i-1],result.lower)
    assertEquals(exact[i],result.upper)
    assertEquals("EJ00000470",result.lower)
    assertEquals("EJ00002358",result.upper)
    assertThrows(UnsupportedOperationException::class.java){
      (result.tokens as MutableList<String>).clear()
    }
  }

  @Test fun actualPresentBoundaryCannotProduceGap() {
    val root=fixture()
    val present="EJ00000470"
    val visits=mutableListOf<Int>()
    val error=assertThrows(IllegalStateException::class.java){
      LabL1SepOctSortedGapSearch.find(present,87000,sorted){p->
        visits.add(p)
        File(root,"sorted-$p.txt").readText()
      }
    }
    assertEquals("L1_SEP_OCT_GAP_CANDIDATE_PRESENT_HOLD",error.message)
    assertEquals(trace,visits)
  }

  @Test fun descriptorMutationAndInvalidCandidateRejectBeforeReader() {
    var reads=0
    val pins=listOf(draw,sorted.copy(sha256=draw.sha256),sorted.copy(url=draw.url),
      sorted.copy(period="115-05-06"),sorted.copy(pageCount=77000))
    for(pin in pins) {
      val error=assertThrows(IllegalStateException::class.java){
        LabL1SepOctSortedGapSearch.find(candidate,87000,pin){reads++;""}
      }
      assertEquals("L1_SEP_OCT_GAP_IDENTITY_HOLD",error.message)
    }
    for(bad in listOf("ej00000471",candidate+"\n","EJ0000047","EJ000004711")){
      assertThrows(IllegalStateException::class.java){
        LabL1SepOctSortedGapSearch.find(bad,87000,sorted){reads++;""}
      }
    }
    assertEquals(0,reads)
  }

  @Test fun crossPageUnbracketedAndInvalidPageNeverBecomeGap() {
    fun tokens(start:Int)= (start until start+50).map{"EJ"+it.toString().padStart(8,'0')}
    val below=tokens(0)
    val above=tokens(1000)
    val visits=mutableListOf<Int>()
    val error=assertThrows(IllegalStateException::class.java){
      LabL1SepOctSortedGapSearch.find(candidate,87000,sorted){p->
        visits.add(p)
        (if(p<=43500) below else above).joinToString("\n")
      }
    }
    assertEquals("L1_SEP_OCT_GAP_UNBRACKETED_HOLD",error.message)
    assertTrue(visits.size in 1..17)
    assertEquals(visits.size,visits.toSet().size)
    val bad=listOf(below.dropLast(1),below.dropLast(1)+below.first(),below+above.first(),below.reversed())
    for(page in bad) assertThrows(IllegalStateException::class.java){
      LabL1SepOctSortedGapSearch.find(candidate,87000,sorted){page.joinToString("\n")}
    }
  }
}
