#include <cmath>
#include <complex>
#include <iostream>
#include <vector>
#include <algorithm>
using namespace std;using cd=complex<double>;
struct Edge{int u,v;double w;};
int main(){
 const int n=4,size=1<<n;const double gamma=.55,beta=.32;
 vector<Edge>edges={{0,1,2},{1,2,1},{2,3,2},{3,0,1},{0,2,1}};
 auto cut=[&](int z){double value=0;for(auto e:edges)if(((z>>e.u)&1)!=((z>>e.v)&1))value+=e.w;return value;};
 vector<cd>state(size);for(int z=0;z<size;z++)state[z]=exp(cd(0,-gamma*cut(z)))/sqrt(double(size));
 double c=cos(beta);cd s(0,-sin(beta));
 for(int q=0;q<n;q++)for(int z=0;z<size;z++)if(!(z&(1<<q))){int y=z|(1<<q);cd a=state[z],b=state[y];state[z]=c*a+s*b;state[y]=s*a+c*b;}
 double expected=0,optimum=0,optProbability=0,maxProb=-1;int best=0;
 for(int z=0;z<size;z++){double p=norm(state[z]);expected+=p*cut(z);optimum=max(optimum,cut(z));if(p>maxProb){maxProb=p;best=z;}}
 for(int z=0;z<size;z++)if(abs(cut(z)-optimum)<1e-9)optProbability+=norm(state[z]);
 cout<<"Quantum network planning QAOA p=1\nExpected objective: "<<expected<<"\n";
 cout<<"Exact classical optimum: "<<optimum<<"\nApproximation ratio: "<<expected/optimum<<"\n";
 cout<<"Optimal-sample probability: "<<optProbability<<"\nMost likely bitstring: ";
 for(int q=n-1;q>=0;q--)cout<<((best>>q)&1);cout<<"\nMost likely cut: "<<cut(best)<<"\n";
}