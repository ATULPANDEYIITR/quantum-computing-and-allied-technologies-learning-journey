// Day 112: Quantum Internet -- C++17 teaching simulation.
#include <cmath>
#include <iostream>
#include <vector>
#include <string>
#include <limits>
using namespace std;
struct Edge { int to; double ms, fidelity; };
int main() {
    vector<vector<Edge>> g(4);
    auto add=[&](int a,int b,double t,double f){g[a].push_back({b,t,f});g[b].push_back({a,t,f});};
    add(0,1,12,.98); add(0,2,20,.995); add(1,3,15,.97); add(2,3,9,.96);
    const double w=.03; vector<double>d(4,numeric_limits<double>::infinity()),lat(4),fid(4,1);
    vector<int>prev(4,-1),used(4); d[0]=0;
    for(int k=0;k<4;k++){int u=-1;for(int i=0;i<4;i++)if(!used[i]&&(u<0||d[i]<d[u]))u=i;
        if(u<0||!isfinite(d[u]))break; used[u]=1;
        for(auto e:g[u]){double c=d[u]+w*e.ms-log(e.fidelity);
            if(c<d[e.to]){d[e.to]=c;lat[e.to]=lat[u]+e.ms;fid[e.to]=fid[u]*e.fidelity;prev[e.to]=u;}}
    }
    vector<int>path;for(int v=3;v!=-1;v=prev[v])path.push_back(v);
    cout<<"Best path: ";for(auto it=path.rbegin();it!=path.rend();++it)cout<<char('A'+*it)<<" ";
    cout<<"\nLatency(ms): "<<lat[3]<<" Fidelity: "<<fid[3]<<" Cost: "<<d[3]<<"\n";
}
