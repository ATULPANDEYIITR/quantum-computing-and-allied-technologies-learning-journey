// Day 109: Quantum Communication -- C++17 teaching simulation.
#include <iostream>
#include <random>
using namespace std;
int main() {
    mt19937 rng(109); uniform_int_distribution<int> bit(0,1);
    const int shots=2000; const double noise=0.02; int sifted=0, errors=0;
    uniform_real_distribution<double> unit(0.0,1.0);
    for(int i=0;i<shots;++i) {
        int sent=bit(rng), basis=bit(rng), receiver=bit(rng);
        int measured=(basis==receiver)?sent:bit(rng);
        if(unit(rng)<noise) measured^=1;
        if(basis==receiver) { ++sifted; errors += (measured!=sent); }
    }
    cout<<"Transmissions: "<<shots<<"\nSifted: "<<sifted<<"\n";
    cout<<"QBER: "<<(sifted?double(errors)/sifted:0.0)<<"\n";
    cout<<"Educational model only; not production QKD.\n";
}
