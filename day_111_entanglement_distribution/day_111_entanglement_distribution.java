// Day 111: Entanglement Distribution -- Java 17 teaching simulation.
import java.util.List;
class Day111EntanglementDistribution {
    static double visibility(double f) {
        if(f<.25||f>1) throw new IllegalArgumentException("F must be in [0.25, 1]");
        return (4*f-1)/3;
    }
    public static void main(String[] args) {
        List<Double> links=List.of(.96,.94,.97); double v=1;
        for(double f:links){System.out.printf("Link fidelity: %.3f%n",f);v*=visibility(f);}
        double end=(1+3*v)/4;
        System.out.printf("End-to-end fidelity: %.4f%n",end);
        System.out.println("Werner F > 0.5 entanglement test: "+(end>.5));
    }
}
