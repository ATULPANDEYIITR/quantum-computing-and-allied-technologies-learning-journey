#include <cmath>
#include <iostream>
#include <vector>
using namespace std;
int main(){
 vector<double>m={2,4,8,16,32},s={.9657,.9373,.8922,.8165,.7110};const double B=.5;
 double xm=0,ym=0;for(double x:m)xm+=x/m.size();for(double y:s)ym+=log(y-B)/s.size();
 double num=0,den=0;for(size_t i=0;i<m.size();i++){num+=(m[i]-xm)*(log(s[i]-B)-ym);den+=(m[i]-xm)*(m[i]-xm);}
 double p=exp(num/den);
 cout<<"RB decay parameter: "<<p<<"\nSingle-qubit infidelity proxy: "<<(1-p)/2<<"\n";
 cout<<"Synthetic survival data; fixed B=0.5, no uncertainty interval.\n";
}