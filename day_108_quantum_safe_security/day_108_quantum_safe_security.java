import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.Set;

public class QuantumSafeMigration {

    private static final Set<String> QUANTUM_VULNERABLE = Set.of(
        "RSA-2048",
        "RSA-3072",
        "ECDSA-P256",
        "ECC-P384",
        "ECDH-P256"
    );

    private static final Set<String> VALID_SENSITIVITY = Set.of(
        "LOW", "MEDIUM", "HIGH", "CRITICAL"
    );

    private static final Map<String, Integer> EXPOSURE_SCORES =
        Map.of(
            "INTERNET", 30,
            "INTERNAL", 20,
            "ISOLATED", 10
        );

    record CryptoAsset(
        String id,
        String name,
        String algorithm,
        String type,
        String sensitivity,
        int lifetime,
        String exposure,
        int complexity,
        boolean replacementAvailable
    ) {}

    record Assessment(
        CryptoAsset asset,
        boolean quantumVulnerable,
        boolean hndlRisk,
        int priority,
        String recommendation
    ) {}

    private static final List<CryptoAsset> ASSETS = List.of(
        new CryptoAsset(
            "CRYPTO-001", "External TLS Gateway",
            "RSA-2048", "KEY_EXCHANGE", "HIGH",
            15, "INTERNET", 3, true
        ),
        new CryptoAsset(
            "CRYPTO-002", "Digital Signing Service",
            "ECDSA-P256", "SIGNATURE", "CRITICAL",
            20, "INTERNET", 4, true
        ),
        new CryptoAsset(
            "CRYPTO-003", "Database Encryption",
            "AES-256", "ENCRYPTION", "HIGH",
            15, "INTERNAL", 2, true
        ),
        new CryptoAsset(
            "CRYPTO-004", "Document Integrity",
            "SHA-256", "HASH", "MEDIUM",
            5, "INTERNAL", 1, true
        ),
        new CryptoAsset(
            "CRYPTO-005", "Legacy VPN",
            "RSA-3072", "KEY_EXCHANGE", "HIGH",
            10, "INTERNET", 5, true
        ),
        new CryptoAsset(
            "CRYPTO-006", "Offline Archive",
            "ECC-P384", "KEY_EXCHANGE", "CRITICAL",
            25, "ISOLATED", 4, true
        )
    );

    private static void validate(CryptoAsset asset) {
        if (
            asset.id() == null || asset.id().isBlank() ||
            asset.name() == null || asset.name().isBlank() ||
            asset.algorithm() == null || asset.algorithm().isBlank()
        ) {
            throw new IllegalArgumentException(
                "Required asset fields are missing."
            );
        }

        if (asset.lifetime() < 0) {
            throw new IllegalArgumentException(
                "Lifetime cannot be negative."
            );
        }

        if (asset.complexity() < 1 || asset.complexity() > 5) {
            throw new IllegalArgumentException(
                "Complexity must be between 1 and 5."
            );
        }

        if (!EXPOSURE_SCORES.containsKey(asset.exposure())) {
            throw new IllegalArgumentException(
                "Invalid exposure classification."
            );
        }

        if (!VALID_SENSITIVITY.contains(asset.sensitivity())) {
            throw new IllegalArgumentException(
                "Invalid sensitivity classification."
            );
        }
    }

    private static boolean isQuantumVulnerable(CryptoAsset asset) {
        return QUANTUM_VULNERABLE.contains(
            asset.algorithm().toUpperCase()
        );
    }

    private static boolean requiresHndlProtection(CryptoAsset asset) {
        return (
            Set.of("HIGH", "CRITICAL").contains(asset.sensitivity()) &&
            asset.lifetime() >= 5
        );
    }

    private static int calculatePriority(CryptoAsset asset) {
        if (!isQuantumVulnerable(asset)) {
            return 0;
        }

        int score =
            40 +
            Math.min(asset.lifetime(), 20) * 2 +
            EXPOSURE_SCORES.get(asset.exposure()) +
            (asset.replacementAvailable() ? 10 : 0) -
            asset.complexity() * 3;

        return Math.max(0, Math.min(100, score));
    }

    private static String recommendation(CryptoAsset asset) {
        if (isQuantumVulnerable(asset)) {
            if (asset.type().equals("SIGNATURE")) {
                return "ML-DSA (FIPS 204) or SLH-DSA (FIPS 205)";
            }

            return "ML-KEM (FIPS 203), hybrid transition where appropriate";
        }

        if (asset.algorithm().startsWith("AES")) {
            return "Retain AES-256; review key management";
        }

        if (asset.algorithm().startsWith("SHA")) {
            return "Retain SHA-256; assess hash security requirements";
        }

        return "Perform cryptographic assessment";
    }

    private static Assessment assess(CryptoAsset asset) {
        validate(asset);

        return new Assessment(
            asset,
            isQuantumVulnerable(asset),
            requiresHndlProtection(asset),
            calculatePriority(asset),
            recommendation(asset)
        );
    }

    public static void main(String[] args) {
        try {
            List<Assessment> results = new ArrayList<>();

            for (CryptoAsset asset : ASSETS) {
                results.add(assess(asset));
            }

            results.sort(
                Comparator.comparingInt(Assessment::priority)
                    .reversed()
            );

            System.out.println(
                "QUANTUM-SAFE SECURITY MIGRATION ASSESSMENT"
            );

            System.out.println("=".repeat(80));

            int vulnerableCount = 0;
            int hndlCount = 0;

            for (Assessment result : results) {
                CryptoAsset asset = result.asset();

                System.out.println("\nAsset: " + asset.name());
                System.out.println("ID: " + asset.id());
                System.out.println("Algorithm: " + asset.algorithm());

                System.out.println(
                    "Quantum vulnerable: " +
                    result.quantumVulnerable()
                );

                System.out.println(
                    "HNDL risk: " + result.hndlRisk()
                );

                System.out.println(
                    "Migration priority: " +
                    result.priority() + "/100"
                );

                System.out.println(
                    "Recommendation: " + result.recommendation()
                );

                if (result.quantumVulnerable()) {
                    vulnerableCount++;
                }

                if (result.hndlRisk()) {
                    hndlCount++;
                }
            }

            System.out.println("\n" + "=".repeat(80));
            System.out.println("ASSESSMENT SUMMARY");
            System.out.println("Total assets: " + results.size());
            System.out.println(
                "Quantum-vulnerable assets: " + vulnerableCount
            );
            System.out.println(
                "Assets with HNDL risk: " + hndlCount
            );

            System.out.println("\nMIGRATION STRATEGY");
            System.out.println("1. Discover cryptographic assets.");
            System.out.println("2. Classify algorithms and data sensitivity.");
            System.out.println("3. Prioritize vulnerable systems.");
            System.out.println("4. Deploy approved post-quantum algorithms.");
            System.out.println("5. Validate interoperability and security.");
            System.out.println("6. Monitor and reassess cryptographic assets.");

        } catch (IllegalArgumentException error) {
            System.err.println(
                "Assessment failed: " + error.getMessage()
            );

            System.exit(1);
        }
    }
}
