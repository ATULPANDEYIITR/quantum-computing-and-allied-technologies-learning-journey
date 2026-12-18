#include <cmath>
#include <complex>
#include <iostream>
#include <array>
using namespace std; using cd=complex<double>;
using State=array<cd,2>;
State rx(State v,double t){double c=cos(t/2);cd s(0,-sin(t/2));return {c*v[0]+s*v[1],s*v[0]+c*v[1]};}
State rz(State v,double t){return {exp(cd(0,-t/2))*v[0],exp(cd(0,t/2))*v[1]};}
double fidelity(State a,State b){cd dot=conj(a[0])*b[0]+conj(a[1])*b[1];return norm(dot);}
int main(){
 const double a=.7,b=1.2,time=1;const int steps=80;double w=hypot(a,b),c=cos(w*time),s=sin(w*time)/w;
 State exact={cd(c,-b*s),cd(0,-a*s)},state={cd(1,0),cd(0,0)};double dt=time/steps;
 for(int i=0;i<steps;i++){state=rz(state,2*b*dt);state=rx(state,2*a*dt);}
 cout<<"Hamiltonian H=aX+bZ; steps="<<steps<<"\n";
 cout<<"Exact state: "<<exact[0]<<", "<<exact[1]<<"\n";
 cout<<"Trotter state: "<<state[0]<<", "<<state[1]<<"\n";
 cout<<"Fidelity: "<<fidelity(exact,state)<<"\n";
}