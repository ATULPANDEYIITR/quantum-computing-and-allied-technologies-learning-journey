import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Random;

/**
 * E91 Entanglement-Based Quantum Key Distribution Simulator.
 *
 * Implements singlet-state correlations, measurement basis selection,
 * key sifting, CHSH testing, and sample-based QBER estimation.
 *
 * Educational simulator, not a complete secure QKD implementation.
 */
public final class E91Simulator {

    private static final double[] ALICE_BASES = {0.0, 45.0};
    private static final double[] BOB_BASES = {22.5, 67.5, 90.0};

    private static final double CLASSICAL_LIMIT = 2.0;
    private static final double QUANTUM_MAXIMUM = 2.0 * Math.sqrt(2.0);

    private E91Simulator() {
    }

    private record Parameters(
        int rounds,
        double visibility,
        double sampleFraction,
        long seed
    ) {
        void validate() {
            if (rounds < 100 || rounds > 10_000_000) {
                throw new IllegalArgumentException(
                    "Rounds must be between 100 and 10000000."
                );
            }

            if (!Double.isFinite(visibility) ||
                visibility < 0.0 || visibility > 1.0) {
                throw new IllegalArgumentException(
                    "Visibility must be between 0 and 1."
                );
            }

            if (!Double.isFinite(sampleFraction) ||
                sampleFraction < 0.05 || sampleFraction > 0.50) {
                throw new IllegalArgumentException(
                    "Sample fraction must be between 0.05 and 0.50."
                );
            }

            if (seed < 0 || seed > 0xFFFFFFFFL) {
                throw new IllegalArgumentException(
                    "Seed must be an unsigned 32-bit integer."
                );
            }
        }
    }

    private record Measurement(int aliceBit, int bobBit) {
    }

    private record Setting(double aliceAngle, double bobAngle) {
        String label() {
            return "A" + aliceAngle + "_B" + bobAngle;
        }
    }

    private static final class BellStatistics {
        private long count;
        private long signedSum;

        void add(Measurement measurement) {
            count++;

            signedSum += measurement.aliceBit() == measurement.bobBit()
                ? 1
                : -1;
        }

        double expectation() {
            if (count == 0) {
                throw new IllegalStateException(
                    "No observations for Bell-test setting."
                );
            }

            return (double) signedSum / count;
        }
    }

    private static final class Result {
        int keyRounds;
        int bellRounds;
        int sampleCount;
        int sampleErrors;
        int remainingErrors;

        double qber;
        double remainingQber;
        double chsh;

        boolean bellViolation;
        boolean bellAvailable;
        boolean rawKeysMatch;

        String aliceRawKey;
        String bobRawKey;

        final Map<String, Double> correlations = new LinkedHashMap<>();
        final List<String> insufficientSettings = new ArrayList<>();
    }

    private static final Setting[] CHSH_SETTINGS = {
        new Setting(0.0, 22.5),
        new Setting(0.0, 67.5),
        new Setting(45.0, 22.5),
        new Setting(45.0, 67.5)
    };

    private static double correlation(
        double aliceAngle,
        double bobAngle,
        double visibility
    ) {
        double difference = Math.toRadians(aliceAngle - bobAngle);

        return -visibility * Math.cos(2.0 * difference);
    }

    private static Measurement measure(
        double aliceAngle,
        double bobAngle,
        double visibility,
        Random random
    ) {
        int aliceBit = random.nextBoolean() ? 1 : 0;

        double probabilityEqual =
            (1.0 + correlation(aliceAngle, bobAngle, visibility)) / 2.0;

        int bobBit = random.nextDouble() < probabilityEqual
            ? aliceBit
            : 1 - aliceBit;

        return new Measurement(aliceBit, bobBit);
    }

    private static Result simulate(Parameters parameters) {
        parameters.validate();

        Random random = new Random(parameters.seed());

        List<Measurement> keyRounds = new ArrayList<>();

        Map<Setting, BellStatistics> bellData = new LinkedHashMap<>();

        for (Setting setting : CHSH_SETTINGS) {
            bellData.put(setting, new BellStatistics());
        }

        for (int i = 0; i < parameters.rounds(); i++) {
            double aliceAngle =
                ALICE_BASES[random.nextInt(ALICE_BASES.length)];

            double bobAngle =
                BOB_BASES[random.nextInt(BOB_BASES.length)];

            Measurement measurement = measure(
                aliceAngle,
                bobAngle,
                parameters.visibility(),
                random
            );

            if (aliceAngle == 0.0 && bobAngle == 90.0) {
                keyRounds.add(measurement);
            } else {
                Setting setting = new Setting(aliceAngle, bobAngle);

                BellStatistics statistics = bellData.get(setting);

                if (statistics != null) {
                    statistics.add(measurement);
                }
            }
        }

        Result result = new Result();

        result.keyRounds = keyRounds.size();
        result.bellRounds = parameters.rounds() - result.keyRounds;

        result.bellAvailable = true;

        for (Setting setting : CHSH_SETTINGS) {
            BellStatistics statistics = bellData.get(setting);

            if (statistics.count == 0) {
                result.insufficientSettings.add(setting.label());
                result.bellAvailable = false;
            } else {
                result.correlations.put(
                    setting.label(),
                    statistics.expectation()
                );
            }
        }

        if (result.bellAvailable) {
            double e00 = result.correlations.get("A0.0_B22.5");
            double e01 = result.correlations.get("A0.0_B67.5");
            double e10 = result.correlations.get("A45.0_B22.5");
            double e11 = result.correlations.get("A45.0_B67.5");

            result.chsh = Math.abs(e00 - e01 + e10 + e11);

            result.bellViolation = result.chsh > CLASSICAL_LIMIT;
        }

        result.sampleCount = (int) Math.floor(
            result.keyRounds * parameters.sampleFraction()
        );

        List<Integer> indices = new ArrayList<>();

        for (int i = 0; i < result.keyRounds; i++) {
            indices.add(i);
        }

        Collections.shuffle(indices, random);

        boolean[] disclosed = new boolean[result.keyRounds];

        for (int i = 0; i < result.sampleCount; i++) {
            disclosed[indices.get(i)] = true;
        }

        StringBuilder aliceKey = new StringBuilder();
        StringBuilder bobKey = new StringBuilder();

        for (int i = 0; i < result.keyRounds; i++) {
            Measurement measurement = keyRounds.get(i);

            if (disclosed[i]) {
                if (measurement.aliceBit() != measurement.bobBit()) {
                    result.sampleErrors++;
                }
            } else {
                aliceKey.append(measurement.aliceBit());
                bobKey.append(measurement.bobBit());
            }
        }

        result.aliceRawKey = aliceKey.toString();
        result.bobRawKey = bobKey.toString();

        for (int i = 0; i < aliceKey.length(); i++) {
            if (aliceKey.charAt(i) != bobKey.charAt(i)) {
                result.remainingErrors++;
            }
        }

        result.qber = result.sampleCount == 0
            ? Double.NaN
            : (double) result.sampleErrors / result.sampleCount;

        result.remainingQber = aliceKey.length() == 0
            ? Double.NaN
            : (double) result.remainingErrors / aliceKey.length();

        result.rawKeysMatch =
            result.aliceRawKey.equals(result.bobRawKey);

        return result;
    }

    private static String jsonRate(double value) {
        return Double.isNaN(value)
            ? "null"
            : String.format(java.util.Locale.ROOT, "%.6f", value);
    }

    private static String toJson(
        Parameters parameters,
        Result result
    ) {
        StringBuilder json = new StringBuilder();

        json.append("{\n");
        json.append("  \"protocol\": \"E91\",\n");

        json.append("  \"parameters\": {\n");
        json.append("    \"rounds\": ").append(parameters.rounds()).append(",\n");
        json.append("    \"visibility\": ").append(parameters.visibility()).append(",\n");
        json.append("    \"sample_fraction\": ").append(parameters.sampleFraction()).append(",\n");
        json.append("    \"seed\": ").append(parameters.seed()).append("\n");
        json.append("  },\n");

        json.append("  \"statistics\": {\n");
        json.append("    \"key_rounds\": ").append(result.keyRounds).append(",\n");
        json.append("    \"bell_test_rounds\": ").append(result.bellRounds).append(",\n");
        json.append("    \"disclosed_key_sample\": ").append(result.sampleCount).append(",\n");
        json.append("    \"remaining_raw_key_bits\": ")
            .append(result.aliceRawKey.length()).append("\n");
        json.append("  },\n");

        json.append("  \"bell_test\": {\n");
        json.append("    \"chsh_value\": ");

        json.append(result.bellAvailable
            ? String.format(java.util.Locale.ROOT, "%.6f", result.chsh)
            : "null");

        json.append(",\n");
        json.append("    \"classical_limit\": ").append(CLASSICAL_LIMIT).append(",\n");
        json.append("    \"quantum_maximum\": ").append(QUANTUM_MAXIMUM).append(",\n");
        json.append("    \"bell_inequality_violated\": ")
            .append(result.bellViolation).append(",\n");

        json.append("    \"correlations\": {\n");

        int index = 0;

        for (Map.Entry<String, Double> entry : result.correlations.entrySet()) {
            json.append("      \"").append(entry.getKey()).append("\": ");

            json.append(String.format(
                java.util.Locale.ROOT,
                "%.6f",
                entry.getValue()
            ));

            if (++index < result.correlations.size()) {
                json.append(",");
            }

            json.append("\n");
        }

        json.append("    },\n");
        json.append("    \"insufficient_settings\": [");

        for (int i = 0; i < result.insufficientSettings.size(); i++) {
            if (i > 0) json.append(", ");

            json.append("\"")
                .append(result.insufficientSettings.get(i))
                .append("\"");
        }

        json.append("]\n");
        json.append("  },\n");

        json.append("  \"key_analysis\": {\n");
        json.append("    \"sample_errors\": ").append(result.sampleErrors).append(",\n");
        json.append("    \"estimated_qber\": ").append(jsonRate(result.qber)).append(",\n");
        json.append("    \"remaining_errors\": ").append(result.remainingErrors).append(",\n");
        json.append("    \"remaining_qber\": ").append(jsonRate(result.remainingQber)).append(",\n");

        json.append("    \"alice_raw_key\": \"")
            .append(result.aliceRawKey).append("\",\n");

        json.append("    \"bob_raw_key\": \"")
            .append(result.bobRawKey).append("\",\n");

        json.append("    \"raw_keys_match\": ")
            .append(result.rawKeysMatch).append("\n");

        json.append("  },\n");

        json.append("  \"security_notice\": ");
        json.append("\"Educational simulation only. Error correction, ");
        json.append("authentication, finite-key analysis and privacy ");
        json.append("amplification are not implemented.\"\n");

        json.append("}");

        return json.toString();
    }

    private static Parameters parseArguments(String[] args) {
        int rounds = 100000;
        double visibility = 1.0;
        double sampleFraction = 0.20;
        long seed = 42;

        if (args.length % 2 != 0) {
            throw new IllegalArgumentException(
                "Arguments must be supplied as flag-value pairs."
            );
        }

        for (int i = 0; i < args.length; i += 2) {
            String flag = args[i];
            String value = args[i + 1];

            switch (flag) {
                case "--rounds" -> rounds = Integer.parseInt(value);
                case "--visibility" -> visibility = Double.parseDouble(value);
                case "--sample" -> sampleFraction = Double.parseDouble(value);
                case "--seed" -> seed = Long.parseLong(value);
                default -> throw new IllegalArgumentException(
                    "Unknown argument: " + flag
                );
            }
        }

        return new Parameters(rounds, visibility, sampleFraction, seed);
    }

    public static void main(String[] args) {
        try {
            Parameters parameters = parseArguments(args);

            Result result = simulate(parameters);

            System.out.println(toJson(parameters, result));

        } catch (IllegalArgumentException exception) {
            System.err.println("Input error: " + exception.getMessage());
            System.exit(2);
        }
    }
}
