// Day 109: Quantum Communication -- Java 17 teaching simulation.
import java.util.Random;
class Day109QuantumCommunication {
    public static void main(String[] args) {
        Random r = new Random(109); int shots=2000, sifted=0, errors=0; double noise=.02;
        for(int i=0;i<shots;i++){
            int bit=r.nextInt(2), basis=r.nextInt(2), receiver=r.nextInt(2);
            int measured=basis==receiver?bit:r.nextInt(2);
            if(r.nextDouble()<noise) measured^=1;
            if(basis==receiver){sifted++;if(measured!=bit)errors++;}
        }
        System.out.printf("Transmissions: %d, sifted: %d, errors: %d%n",shots,sifted,errors);
        System.out.printf("QBER: %.4f%n",sifted==0?0.0:(double)errors/sifted);
        System.out.println("Teaching model only; not a secure QKD implementation.");
    }
}
