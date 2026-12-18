"use strict";
const m=[2,4,8,16,32],survival=[.9657,.9373,.8922,.8165,.7110],B=.5;
const xbar=m.reduce((a,b)=>a+b,0)/m.length,y=survival.map(v=>Math.log(v-B)),ybar=y.reduce((a,b)=>a+b,0)/y.length;
let numerator=0,denominator=0;
for(let i=0;i<m.length;i++){numerator+=(m[i]-xbar)*(y[i]-ybar);denominator+=(m[i]-xbar)**2;}
const p=Math.exp(numerator/denominator);
console.log({depths:m,survival,decayParameter:p,singleQubitInfidelityProxy:(1-p)/2});
console.log("Illustrative fit with fixed offset B=0.5; no statistical confidence interval.");