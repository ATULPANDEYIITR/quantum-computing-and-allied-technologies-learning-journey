import java.util.*;
class Day119QuantumResearchIndustryLandscape {
    record Entry(String id,String type,String domain,String modality,int year,String evidence){}
    public static void main(String[]args){
        List<Entry> rows=List.of(
          new Entry("P-01","paper","algorithm","simulation",2024,"peer_reviewed"),
          new Entry("P-02","paper","error_correction","superconducting",2025,"peer_reviewed"),
          new Entry("H-01","program","hardware","trapped_ion",2025,"independent_measurement"),
          new Entry("C-01","company","hardware","photonic",2026,"company_claim"),
          new Entry("S-01","standard","cryptography","post_quantum",2024,"published_standard"),
          new Entry("P-03","paper","sensing","neutral_atom",2026,"preprint"),
          new Entry("C-02","company","software","hybrid",2025,"company_claim"));
        Map<String,Long>types=new TreeMap<>(),evidence=new TreeMap<>();Map<Integer,Long>years=new TreeMap<>();
        for(Entry e:rows){types.merge(e.type(),1L,Long::sum);evidence.merge(e.evidence(),1L,Long::sum);years.merge(e.year(),1L,Long::sum);}
        System.out.println("Synthetic quantum landscape");System.out.println("Source types: "+types);
        System.out.println("Evidence levels: "+evidence);System.out.println("Years: "+years);
        System.out.println("No entry represents a verified claim about an actual organization.");
    }
}