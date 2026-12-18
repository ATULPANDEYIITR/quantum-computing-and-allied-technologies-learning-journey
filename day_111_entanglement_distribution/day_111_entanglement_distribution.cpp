// Day 111: Entanglement Distribution -- C++17 teaching simulation.
#include <iostream>
#include <vector>
#include <stdexcept>
using namespace std;
double visibility(double f) {
    if(f<.25 || f>1.0) throw invalid_argument("F must be in [0.25, 1]");
    return (4*f-1)/3;
}
int main() {
    vector<double> links={.96,.94,.97}; double v=1.0;
    for(double f:links) { cout<<"Link fidelity: "<<f<<"\n"; v*=visibility(f); }
    double endF=(1+3*v)/4;
    cout<<"End-to-end fidelity: "<<endF<<"\n";
    cout<<"Entangled by Werner F > 0.5 criterion: "<<(endF>.5?"yes":"no")<<"\n";
}
