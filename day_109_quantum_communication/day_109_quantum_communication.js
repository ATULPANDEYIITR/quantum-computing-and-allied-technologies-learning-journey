// Day 109: Quantum Communication -- Node.js teaching simulation.
"use strict";
const { randomInt, randomBytes } = require("node:crypto");
const shots = 2000, channelError = 0.02;
let sifted = 0, errors = 0;
for (let i = 0; i < shots; i++) {
  const bit = randomInt(2), basis = randomInt(2), receiverBasis = randomInt(2);
  let measured = basis === receiverBasis ? bit : randomInt(2);
  if (randomBytes(1)[0] / 256 < channelError) measured ^= 1;
  if (basis === receiverBasis) { sifted++; if (measured !== bit) errors++; }
}
console.log({ transmissions: shots, siftedBits: sifted, errors,
  qber: sifted ? errors / sifted : 0 });
console.log("Educational channel model only; not a secure QKD implementation.");
