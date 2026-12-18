"use strict";
const rows=[
 ["P-01","paper","algorithm","simulation",2024,"peer_reviewed"],
 ["P-02","paper","error_correction","superconducting",2025,"peer_reviewed"],
 ["H-01","program","hardware","trapped_ion",2025,"independent_measurement"],
 ["C-01","company","hardware","photonic",2026,"company_claim"],
 ["S-01","standard","cryptography","post_quantum",2024,"published_standard"],
 ["P-03","paper","sensing","neutral_atom",2026,"preprint"],
 ["C-02","company","software","hybrid",2025,"company_claim"]];
function counts(index){return Object.fromEntries([...new Set(rows.map(r=>r[index]))].sort().map(k=>[k,rows.filter(r=>r[index]===k).length]));}
console.log("Synthetic quantum landscape example");
console.log({sourceTypes:counts(1),evidenceLevels:counts(5),years:counts(4)});
console.log("All records are synthetic and make no claims about real organizations.");