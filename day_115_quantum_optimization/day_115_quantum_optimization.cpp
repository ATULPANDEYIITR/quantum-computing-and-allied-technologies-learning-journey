#include <cmath>
#include <complex>
#include <iostream>
#include <vector>
using namespace std;using cd=complex<double>;
int main(){
 const int n=3,size=1<<n;const double gamma=.8,beta=.45;
 vector<pair<int,int>> edges={{0,1},{1,2},{0,2}};
 auto cut=[&](int z){int c=0;for(auto [u,v]:edges)c+=(((z>>u)&1)!=((z>>v)&1));return c;};
 vector<cd> state(size);for(int z=0;z<size;z++)state[z]=exp(cd(0,-gamma*cut(z)))/sqrt(double(size));
 double c=cos(beta);cd s(0,-sin(beta));
 for(int q=0;q<n;q++)for(int z=0;z<size;z++)if(!(z&(1<<q))){int y=z|(1<<q);cd a=state[z],b=state[y];state[z]=c*a+s*b;state[y]=s*a+c*b;}
 double expected=0;int optimum=0;for(int z=0;z<size;z++){expected+=norm(state[z])*cut(z);optimum=max(optimum,cut(z));}
 cout<<"QAOA p=1 MaxCut; expected cut: "<<expected<<"\n";
 cout<<"Exact classical optimum: "<<optimum<<"\nApproximation ratio: "<<expected/optimum<<"\n";
}