CREATE SCHEMA IF NOT EXISTS quantum_day_119;
DROP TABLE IF EXISTS quantum_day_119.landscape_evidence;
CREATE TABLE quantum_day_119.landscape_evidence(
 record_id TEXT PRIMARY KEY, source_type TEXT NOT NULL CHECK(source_type IN('paper','program','company','standard')),
 research_domain TEXT NOT NULL, technology_modality TEXT NOT NULL, publication_year INTEGER NOT NULL,
 evidence_level TEXT NOT NULL CHECK(evidence_level IN('peer_reviewed','preprint','independent_measurement','company_claim','published_standard')),
 description TEXT NOT NULL
);
INSERT INTO quantum_day_119.landscape_evidence VALUES
('P-01','paper','algorithm','simulation',2024,'peer_reviewed','Synthetic example: algorithm simulation paper'),
('P-02','paper','error_correction','superconducting',2025,'peer_reviewed','Synthetic example: error correction study'),
('H-01','program','hardware','trapped_ion',2025,'independent_measurement','Synthetic example: hardware program'),
('C-01','company','hardware','photonic',2026,'company_claim','Synthetic example: company announcement'),
('S-01','standard','cryptography','post_quantum',2024,'published_standard','Synthetic example: published standard'),
('P-03','paper','sensing','neutral_atom',2026,'preprint','Synthetic example: sensing preprint'),
('C-02','company','software','hybrid',2025,'company_claim','Synthetic example: software announcement');
SELECT source_type,COUNT(*) AS records FROM quantum_day_119.landscape_evidence GROUP BY source_type ORDER BY source_type;
SELECT evidence_level,COUNT(*) AS records FROM quantum_day_119.landscape_evidence GROUP BY evidence_level ORDER BY evidence_level;
SELECT publication_year,COUNT(*) AS records FROM quantum_day_119.landscape_evidence GROUP BY publication_year ORDER BY publication_year;
-- All inserted rows are synthetic examples, not current industry research findings.