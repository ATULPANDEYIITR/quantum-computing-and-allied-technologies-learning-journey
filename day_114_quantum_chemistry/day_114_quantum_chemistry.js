"use strict";
const A=-1.05,B=.35,D=.55;
function energy(t){const c=Math.cos(t/2),s=Math.sin(t/2);return A*c*c+D*s*s+2*B*c*s;}
const exact=(A+D-Math.sqrt((A-D)**2+4*B*B))/2;
let min=Infinity,best=0,N=20000;
for(let i=0;i<=N;i++){const t=-Math.PI+2*Math.PI*i/N,e=energy(t);if(e<min){min=e;best=t;}}
console.log("Illustrative two-state molecular Hamiltonian; not an ab initio chemistry result.");
console.log({exactGroundEnergy:exact,variationalGridMinimum:min,thetaRadians:best,energyError:min-exact});