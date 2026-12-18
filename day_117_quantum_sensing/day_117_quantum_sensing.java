import java.util.Random;
class Day117QuantumSensing {
    public static void main(String[]args){
        int shots=5000;double phase=.20,p=(1+Math.sin(phase))/2;Random r=new Random(117);int ones=0;
        for(int i=0;i<shots;i++)if(r.nextDouble()<p)ones++;
        double observed=(double)ones/shots,estimate=Math.asin(Math.max(-1,Math.min(1,2*observed-1)));
        System.out.printf("True phase %.5f rad; observed P(1) %.5f (%d/%d)%n",phase,observed,ones,shots);
        System.out.printf("Estimated phase %.5f rad; absolute error %.5f rad%n",estimate,Math.abs(estimate-phase));
        System.out.printf("Quadrature shot-noise scale: %.5f rad%n",1/Math.sqrt(shots));
        System.out.println("Idealized Ramsey model; decoherence and readout bias omitted.");
    }
}