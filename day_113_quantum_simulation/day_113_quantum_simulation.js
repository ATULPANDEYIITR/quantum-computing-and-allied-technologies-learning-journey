"use strict";
const A=.7, B=1.2, TIME=1, STEPS=80;
const add=(x,y)=>[x[0]+y[0],x[1]+y[1]];
const mul=(x,y)=>[x[0]*y[0]-x[1]*y[1],x[0]*y[1]+x[1]*y[0]];
const scale=(x,s)=>[x[0]*s,x[1]*s];
const expi=t=>[Math.cos(t),Math.sin(t)];
function rx(v,t){const c=Math.cos(t/2),s=[0,-Math.sin(t/2)];return [add(scale(v[0],c),mul(s,v[1])),add(mul(s,v[0]),scale(v[1],c))];}
function rz(v,t){return [mul(expi(-t/2),v[0]),mul(expi(t/2),v[1])];}
function exact(t){const w=Math.hypot(A,B),c=Math.cos(w*t),s=Math.sin(w*t)/w;return [[c,-B*s],[0,-A*s]];}
function fidelity(x,y){const dot=add(mul([x[0][0],-x[0][1]],y[0]),mul([x[1][0],-x[1][1]],y[1]));return dot[0]**2+dot[1]**2;}
let state=[[1,0],[0,0]],dt=TIME/STEPS;
for(let i=0;i<STEPS;i++){state=rz(state,2*B*dt);state=rx(state,2*A*dt);}
console.log({hamiltonian:"aX + bZ",a:A,b:B,time:TIME,steps:STEPS,exactState:exact(TIME),trotterState:state,fidelity:fidelity(exact(TIME),state)});