"use strict";
const edges=[[0,1],[1,2],[0,2]],n=3,size=1<<n,gamma=.8,beta=.45;
const cut=z=>edges.reduce((s,[u,v])=>s+(((z>>u)&1)!==((z>>v)&1)?1:0),0);
const state=Array.from({length:size},(_,z)=>{const a=-gamma*cut(z);return [Math.cos(a)/Math.sqrt(size),Math.sin(a)/Math.sqrt(size)];});
const mul=(a,b)=>[a[0]*b[0]-a[1]*b[1],a[0]*b[1]+a[1]*b[0]];
const add=(a,b)=>[a[0]+b[0],a[1]+b[1]],scale=(a,x)=>[a[0]*x,a[1]*x];
const c=Math.cos(beta),s=[0,-Math.sin(beta)];
for(let q=0;q<n;q++)for(let z=0;z<size;z++)if(!(z&(1<<q))){const y=z|(1<<q),a=state[z],b=state[y];state[z]=add(scale(a,c),mul(s,b));state[y]=add(mul(s,a),scale(b,c));}
const expected=state.reduce((sum,a,z)=>sum+(a[0]**2+a[1]**2)*cut(z),0);
const optimum=Math.max(...Array.from({length:size},(_,z)=>cut(z)));
console.log({algorithm:"QAOA p=1 MaxCut",edges,gamma,beta,expectedCut:expected,exactClassicalOptimum:optimum,approximationRatio:expected/optimum});