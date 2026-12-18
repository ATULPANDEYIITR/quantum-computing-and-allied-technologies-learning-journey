#!/usr/bin/env python3
"""Day 112: Quantum Internet -- reproducible teaching simulation."""
import heapq, math
edges = {
    "A": [("B", 12, 0.98), ("C", 20, 0.995)],
    "B": [("A", 12, 0.98), ("D", 15, 0.97)],
    "C": [("A", 20, 0.995), ("D", 9, 0.96)],
    "D": [("B", 15, 0.97), ("C", 9, 0.96)]
}
def best_route(source, target, latency_weight=0.03):
    queue, best = [(0.0, source, [source], 0.0, 1.0)], {source: 0.0}
    while queue:
        cost, node, path, latency, fidelity = heapq.heappop(queue)
        if node == target:
            return path, latency, fidelity, cost
        if cost != best[node]:
            continue
        for nxt, delay, quality in edges.get(node, []):
            if not 0 < quality <= 1:
                raise ValueError("Link fidelity must be in (0, 1].")
            step = latency_weight * delay - math.log(quality)
            candidate = cost + step
            if candidate < best.get(nxt, math.inf):
                best[nxt] = candidate
                heapq.heappush(queue, (candidate, nxt, path + [nxt],
                                       latency + delay, fidelity * quality))
    raise ValueError("No route exists")
path, delay, fidelity, cost = best_route("A", "D")
print("Route:", " -> ".join(path))
print(f"Latency: {delay:.1f} ms; path fidelity: {fidelity:.4f}; cost: {cost:.4f}")
