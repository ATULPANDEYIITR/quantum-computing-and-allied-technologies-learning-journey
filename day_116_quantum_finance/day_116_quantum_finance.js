"use strict";
const names=["QTech","Photonics","Cryo","Sensors"],cost=[40,30,20,25],ret=[.14,.12,.10,.11];
const cov=[[.040,.012,.010,.008],[.012,.035,.009,.007],[.010,.009,.025,.006],[.008,.007,.006,.030]];
const budget=70,lambda=1.5;let best=null;
for(let mask=1;mask<(1<<names.length);mask++){
 let c=0,r=0,v=0;for(let i=0;i<4;i++)if(mask>>i&1){c+=cost[i];r+=ret[i];}
 if(c>budget)continue;
 for(let i=0;i<4;i++)for(let j=0;j<4;j++)if((mask>>i&1)&&(mask>>j&1))v+=cov[i][j];
 const utility=r-lambda*v;if(!best||utility>best.utility)best={mask,c,r,v,utility};
}
console.log({selected:names.filter((_,i)=>best.mask>>i&1),cost:best.c,budget,returnProxy:best.r,varianceProxy:best.v,objective:best.utility});
console.log("Synthetic educational inputs only; not an investment recommendation.");