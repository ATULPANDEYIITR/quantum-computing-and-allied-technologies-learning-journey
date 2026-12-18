"use strict";
const edges=[[0,1,2],[1,2,1],[2,3,2],[3,0,1],[0,2,1]],n=4,size=1<<n,gamma=.55,beta=.32;
const cut=z=>edges.reduce((s,[u,v,w])=>s+(((z>>u)&1)!==((z>>v)&1)?w:0),0);
const state=Array.from({length:size},(_,z)=>{const a=-gamma*cut(z);return [Math.cos(a)/Math.sqrt(size),Math.sin(a)/Math.sqrt(size)];});
const add=(a,b)=>[a[0]+b[0],a[1]+b[1]],mul=(a,b)=>[a[0]*b[0]-a[1]*b[1],a[0]*b[1]+a[1]*b[0]],scale=(a,x)=>[a[0]*x,a[1]*x],s=[0,-Math.sin(beta)],c=Math.cos(beta);
for(let q=0;q<n;q++)for(let z=0;z<size;z++)if(!(z&(1<<q))){const y=z|(1<<q),a=state[z],b=state[y];state[z]=add(scale(a,c),mul(s,b));state[y]=add(mul(s,a),scale(b,c));}
const probs=state.map(a=>a[0]**2+a[1]**2),expected=probs.reduce((v,p,z)=>v+p*cut(z),0);
let optimum=0;for(let z=0;z<size;z++)optimum=Math.max(optimum,cut(z));
const optProbability=probs.reduce((v,p,z)=>v+(cut(z)===optimum?p:0),0),best=probs.indexOf(Math.max(...probs));
console.log({project:"Quantum network planning QAOA p=1",edges,expectedObjective:expected,classicalOptimum:optimum,
 approximationRatio:expected/optimum,optimalSampleProbability:optProbability,mostLikelyBitstring:best.toString(2).padStart(n,"0"),mostLikelyCut:cut(best)});
console.log("Statevector prototype only; not a hardware benchmark.");