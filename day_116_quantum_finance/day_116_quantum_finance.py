import itertools
ASSETS=["QTech","Photonics","Cryo","Sensors"]
COST=[40,30,20,25]; RETURN=[.14,.12,.10,.11]
COV=[[.040,.012,.010,.008],[.012,.035,.009,.007],[.010,.009,.025,.006],[.008,.007,.006,.030]]
BUDGET, LAMBDA=70, 1.5
best=None
for bits in itertools.product((0,1),repeat=len(ASSETS)):
    cost=sum(c*x for c,x in zip(COST,bits))
    if cost>BUDGET or not any(bits): continue
    ret=sum(r*x for r,x in zip(RETURN,bits))
    variance=sum(bits[i]*bits[j]*COV[i][j] for i in range(4) for j in range(4))
    utility=ret-LAMBDA*variance
    if best is None or utility>best[0]: best=(utility,bits,cost,ret,variance)
print("Illustrative quantum-finance portfolio selection (classical exhaustive baseline)")
print("Selected:",[ASSETS[i] for i,x in enumerate(best[1]) if x])
print(f"Cost: {best[2]} / budget {BUDGET}; expected return proxy: {best[3]:.4f}")
print(f"Variance proxy: {best[4]:.5f}; risk-adjusted objective: {best[0]:.5f}")
print("Not investment advice or a market forecast; inputs are synthetic.")