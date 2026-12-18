// Day 110: Quantum Repeaters -- Java 17 teaching simulation.
class Day110QuantumRepeaters {
    public static void main(String[] args) {
        int segments=4; double link=.75, swap=.85;
        double probability=Math.pow(link,segments)*Math.pow(swap,segments-1);
        System.out.printf("Segments: %d%n",segments);
        System.out.printf("End-to-end success probability: %.6f%n",probability);
        System.out.printf("Expected link attempts: %.3f%n",1.0/link);
        System.out.println("Assumption: independent equal-probability links and swaps.");
    }
}
