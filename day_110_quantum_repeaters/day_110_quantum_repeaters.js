// Day 110: Quantum Repeaters -- Node.js teaching simulation.
"use strict";
const segments = 4, linkP = 0.75, swapP = 0.85, trials = 100000;
let successes = 0;
for (let t = 0; t < trials; t++) {
  let ok = true;
  for (let i = 0; i < segments; i++) if (Math.random() >= linkP) ok = false;
  for (let i = 0; i < segments - 1; i++) if (Math.random() >= swapP) ok = false;
  if (ok) successes++;
}
const theory = linkP ** segments * swapP ** (segments - 1);
console.log({ segments, trials, simulated: successes / trials, theory,
  expectedAttemptsPerLink: 1 / linkP });
