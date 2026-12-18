// Day 111: Entanglement Distribution -- Node.js teaching simulation.
"use strict";
function visibility(f) {
  if (!Number.isFinite(f) || f < 0.25 || f > 1) throw new RangeError("F must be in [0.25, 1]");
  return (4 * f - 1) / 3;
}
const links = [0.96, 0.94, 0.97];
const vOut = links.map(visibility).reduce((a, b) => a * b, 1);
const endFidelity = (1 + 3 * vOut) / 4;
console.log({ linkFidelities: links, endToEndFidelity: endFidelity,
  entangledByWernerCriterion: endFidelity > 0.5 });
