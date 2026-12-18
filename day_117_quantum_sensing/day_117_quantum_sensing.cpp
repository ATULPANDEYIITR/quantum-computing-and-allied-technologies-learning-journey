#include <cmath>
#include <iostream>
#include <random>
using namespace std;
int main(){
 const int shots=5000;const double phase=.20,p=(1+sin(phase))/2;
 mt19937 rng(117);bernoulli_distribution measure(p);int ones=0;
 for(int i=0;i<shots;i++)ones+=measure(rng);
 double observed=double(ones)/shots;
 double estimate=asin(max(-1.0,min(1.0,2*observed-1)));
 cout<<"True phase: "<<phase<<" rad; observed P(1): "<<observed<<"\n";
 cout<<"Estimated phase: "<<estimate<<" rad; absolute error: "<<abs(estimate-phase)<<"\n";
 cout<<"Quadrature shot-noise scale: "<<1/sqrt(double(shots))<<" rad\n";
 cout<<"Idealized model; decoherence and readout bias omitted.\n";
}