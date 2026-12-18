"use strict";
const shots=5000,truePhase=.20,pOne=(1+Math.sin(truePhase))/2;
let ones=0;for(let i=0;i<shots;i++)if(Math.random()<pOne)ones++;
const observed=ones/shots,estimate=Math.asin(Math.max(-1,Math.min(1,2*observed-1)));
console.log({truePhase,shots,ones,observedProbability:observed,estimatedPhase:estimate,
 absoluteError:Math.abs(estimate-truePhase),quadratureShotNoise:1/Math.sqrt(shots)});
console.log("Idealized Ramsey teaching model; decoherence and detector bias are omitted.");