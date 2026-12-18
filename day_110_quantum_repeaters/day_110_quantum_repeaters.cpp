// Day 110: Quantum Repeaters -- C++17 teaching simulation.
#include <cmath>
#include <iostream>
using namespace std;
int main() {
    const int segments=4; const double pLink=.75, pSwap=.85;
    const double endToEnd=pow(pLink,segments)*pow(pSwap,segments-1);
    cout<<"Segments: "<<segments<<"\n";
    cout<<"Link probability: "<<pLink<<"\nSwap probability: "<<pSwap<<"\n";
    cout<<"End-to-end success probability: "<<endToEnd<<"\n";
    cout<<"Expected attempts per elementary link: "<<1.0/pLink<<"\n";
}
