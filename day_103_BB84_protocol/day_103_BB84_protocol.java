import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

public class BB84Protocol {

    private static final SecureRandom RANDOM = new SecureRandom();
    private static final int MAX_ROUNDS = 1_000_000;
    private static final double SECURITY_THRESHOLD = 0.11;

    private static int randomBit() {
        return RANDOM.nextInt(2);
    }

    private static char randomBasis() {
        return randomBit() == 0 ? 'Z' : 'X';
    }

    private static int measure(
            int preparedBit,
            char preparedBasis,
            char measurementBasis) {

        if (preparedBasis == measurementBasis) {
            return preparedBit;
        }

        return randomBit();
    }

    private static void validate(
            int rounds,
            double eveProbability,
            double sampleRate) {

        if (rounds < 1 || rounds > MAX_ROUNDS) {
            throw new IllegalArgumentException(
                    "Rounds must be between 1 and 1000000."
            );
        }

        if (!Double.isFinite(eveProbability) ||
                eveProbability < 0 || eveProbability > 1) {
            throw new IllegalArgumentException(
                    "Eve probability must be between 0 and 1."
            );
        }

        if (!Double.isFinite(sampleRate) ||
                sampleRate <= 0 || sampleRate >= 1) {
            throw new IllegalArgumentException(
                    "Sample rate must be between 0 and 1."
            );
        }
    }

    public static void simulate(
            int rounds,
            double eveProbability,
            double sampleRate) {

        validate(rounds, eveProbability, sampleRate);

        int[] aliceBits = new int[rounds];
        int[] bobBits = new int[rounds];

        char[] aliceBases = new char[rounds];
        char[] bobBases = new char[rounds];

        for (int i = 0; i < rounds; i++) {
            aliceBits[i] = randomBit();
            aliceBases[i] = randomBasis();
            bobBases[i] = randomBasis();
        }

        int intercepted = 0;

        for (int i = 0; i < rounds; i++) {
            int bit = aliceBits[i];
            char basis = aliceBases[i];

            if (RANDOM.nextDouble() < eveProbability) {
                intercepted++;

                char eveBasis = randomBasis();
                int eveBit = measure(bit, basis, eveBasis);

                bit = eveBit;
                basis = eveBasis;
            }

            bobBits[i] = measure(bit, basis, bobBases[i]);
        }

        List<Integer> siftedPositions = new ArrayList<>();

        for (int i = 0; i < rounds; i++) {
            if (aliceBases[i] == bobBases[i]) {
                siftedPositions.add(i);
            }
        }

        if (siftedPositions.size() < 2) {
            throw new IllegalStateException(
                    "Insufficient matching bases. Increase transmission rounds."
            );
        }

        Collections.shuffle(siftedPositions, RANDOM);

        int sampleSize = Math.max(
                1,
                (int) (siftedPositions.size() * sampleRate)
        );

        sampleSize = Math.min(
                sampleSize,
                siftedPositions.size() - 1
        );

        Set<Integer> samplePositions = new HashSet<>(
                siftedPositions.subList(0, sampleSize)
        );

        int errors = 0;

        for (int position : samplePositions) {
            if (aliceBits[position] != bobBits[position]) {
                errors++;
            }
        }

        double qber = (double) errors / sampleSize;

        StringBuilder aliceKey = new StringBuilder();
        StringBuilder bobKey = new StringBuilder();

        for (int position : siftedPositions) {
            if (!samplePositions.contains(position)) {
                aliceKey.append(aliceBits[position]);
                bobKey.append(bobBits[position]);
            }
        }

        System.out.println("\n========== BB84 SIMULATION ==========");

        System.out.println("Transmitted bits : " + rounds);
        System.out.println("Eve interceptions: " + intercepted);
        System.out.println("Sifted bits      : " + siftedPositions.size());
        System.out.println("Tested bits      : " + sampleSize);
        System.out.println("Detected errors  : " + errors);

        System.out.printf("QBER             : %.2f%%%n", qber * 100);

        System.out.println(
                "Security status  : " +
                (qber < SECURITY_THRESHOLD
                        ? "PASS (threshold check only)"
                        : "FAIL (abort recommended)")
        );

        System.out.println("\nAlice's remaining key: " + aliceKey);
        System.out.println("Bob's remaining key  : " + bobKey);

        if (!aliceKey.toString().equals(bobKey.toString())) {
            System.out.println("WARNING: Remaining keys do not match.");
        }

        System.out.println("=====================================");
    }

    public static void main(String[] args) {
        int rounds = 1000;
        double eveProbability = 0.0;
        double sampleRate = 0.20;

        try {
            for (int i = 0; i < args.length; i++) {
                String argument = args[i];

                if (argument.equals("--help")) {
                    System.out.println(
                            "Usage: java BB84Protocol " +
                            "[--rounds N] [--eve P] [--sample-rate P]"
                    );
                    return;
                }

                if (i + 1 >= args.length) {
                    throw new IllegalArgumentException(
                            "Missing value for " + argument
                    );
                }

                String value = args[++i];

                switch (argument) {
                    case "--rounds":
                        if (!value.matches("[0-9]+")) {
                            throw new IllegalArgumentException(
                                    "Invalid rounds value."
                            );
                        }
                        rounds = Integer.parseInt(value);
                        break;

                    case "--eve":
                        eveProbability = Double.parseDouble(value);
                        break;

                    case "--sample-rate":
                        sampleRate = Double.parseDouble(value);
                        break;

                    default:
                        throw new IllegalArgumentException(
                                "Unknown argument: " + argument
                        );
                }
            }

            simulate(rounds, eveProbability, sampleRate);

        } catch (IllegalArgumentException |
                 IllegalStateException |
                 NumberFormatException exception) {

            System.err.println("Error: " + exception.getMessage());
            System.exit(1);
        }
    }
}
