records=[
 ("P-01","paper","algorithm","simulation",2024,"peer_reviewed"),
 ("P-02","paper","error_correction","superconducting",2025,"peer_reviewed"),
 ("H-01","program","hardware","trapped_ion",2025,"independent_measurement"),
 ("C-01","company","hardware","photonic",2026,"company_claim"),
 ("S-01","standard","cryptography","post_quantum",2024,"published_standard"),
 ("P-03","paper","sensing","neutral_atom",2026,"preprint"),
 ("C-02","company","software","hybrid",2025,"company_claim"),
]
print("Quantum research and industry landscape register (synthetic examples)")
for category in sorted({r[1] for r in records}):
    print(f"{category}: {sum(r[1]==category for r in records)}")
print("\nEvidence by level:")
for level in sorted({r[5] for r in records}):
    print(f"{level}: {sum(r[5]==level for r in records)}")
print("\nBy year:")
for year in sorted({r[4] for r in records}):
    print(f"{year}: {sum(r[4]==year for r in records)}")
print("\nNo organization or company in this sample is a real-world performance claim.")