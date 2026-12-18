CREATE SCHEMA IF NOT EXISTS quantum_day_109;
DROP TABLE IF EXISTS quantum_day_109.transmissions;
CREATE TABLE quantum_day_109.transmissions (
  shot_id INTEGER PRIMARY KEY, sender_basis SMALLINT NOT NULL CHECK(sender_basis IN (0,1)),
  receiver_basis SMALLINT NOT NULL CHECK(receiver_basis IN (0,1)),
  sent_bit SMALLINT NOT NULL CHECK(sent_bit IN (0,1)),
  measured_bit SMALLINT NOT NULL CHECK(measured_bit IN (0,1))
);
INSERT INTO quantum_day_109.transmissions VALUES
(1,0,0,0,0),(2,0,1,1,0),(3,1,1,1,0),(4,1,1,0,1),(5,0,0,1,1),(6,1,0,0,1);
SELECT COUNT(*) AS transmitted,
       COUNT(*) FILTER (WHERE sender_basis=receiver_basis) AS sifted,
       COUNT(*) FILTER (WHERE sender_basis=receiver_basis AND sent_bit<>measured_bit) AS errors,
       ROUND(COUNT(*) FILTER (WHERE sender_basis=receiver_basis AND sent_bit<>measured_bit)::numeric /
         NULLIF(COUNT(*) FILTER (WHERE sender_basis=receiver_basis),0),4) AS qber
FROM quantum_day_109.transmissions;
-- Synthetic teaching records; real QKD needs authenticated classical communication and protocol security proofs.