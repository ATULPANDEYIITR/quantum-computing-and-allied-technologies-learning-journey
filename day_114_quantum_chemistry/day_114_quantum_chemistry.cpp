#include <cmath>
#include <iostream>
#include <limits>
using namespace std;
double energy(double t,double a,double b,double d){double c=cos(t/2),s=sin(t/2);return a*c*c+d*s*s+2*b*c*s;}
int main(){
 const double a=-1.05,b=.35,d=.55;double exact=(a+d-sqrt((a-d)*(a-d)+4*b*b))/2;
 double best=numeric_limits<double>::infinity(),theta=0;const int n=20000;
 for(int i=0;i<=n;i++){double t=-M_PI+2*M_PI*i/n,e=energy(t,a,b,d);if(e<best){best=e;theta=t;}}
 cout<<"Illustrative two-state molecular Hamiltonian (not ab initio).\n";
 cout<<"Exact ground energy: "<<exact<<"\nVariational minimum: "<<best<<"\n";
 cout<<"Theta: "<<theta<<" rad; energy error: "<<best-exact<<"\n";
}