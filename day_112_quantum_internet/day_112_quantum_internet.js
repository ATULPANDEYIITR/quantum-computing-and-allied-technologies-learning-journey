// Day 112: Quantum Internet -- Node.js teaching simulation.
"use strict";
const graph = { A: [["B",12,.98],["C",20,.995]], B: [["A",12,.98],["D",15,.97]],
  C: [["A",20,.995],["D",9,.96]], D: [["B",15,.97],["C",9,.96]] };
function route(src, dst, w = .03) {
  const dist = { [src]: 0 }, state = { [src]: { path:[src], latency:0, fidelity:1 } }, seen = new Set();
  while (true) {
    const node = Object.keys(dist).filter(x => !seen.has(x)).sort((a,b)=>dist[a]-dist[b])[0];
    if (!node) throw new Error("No route");
    if (node === dst) return { ...state[node], cost: dist[node] };
    seen.add(node);
    for (const [to, ms, f] of graph[node]) {
      if (!(f > 0 && f <= 1)) throw new RangeError("Fidelity must be in (0,1]");
      const c = dist[node] + w * ms - Math.log(f);
      if (c < (dist[to] ?? Infinity)) {
        dist[to] = c;
        state[to] = { path:[...state[node].path,to], latency:state[node].latency+ms,
          fidelity:state[node].fidelity*f };
      }
    }
  }
}
console.log(route("A","D"));
