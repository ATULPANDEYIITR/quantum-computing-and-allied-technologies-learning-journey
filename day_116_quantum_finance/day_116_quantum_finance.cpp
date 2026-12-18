#include <iostream>
#include <vector>
#include <string>
using namespace std;
int main(){
 vector<string> names={"QTech","Photonics","Cryo","Sensors"};
 double cost[]={40,30,20,25},ret[]={.14,.12,.10,.11};
 double cov[4][4]={{.040,.012,.010,.008},{.012,.035,.009,.007},{.010,.009,.025,.006},{.008,.007,.006,.030}};
 const double budget=70,lambda=1.5;double best=-1e9,bCost=0,bRet=0,bVar=0;int bestMask=0;
 for(int mask=1;mask<16;mask++){double c=0,r=0,v=0;for(int i=0;i<4;i++)if(mask>>i&1){c+=cost[i];r+=ret[i];}
 if(c>budget)continue;for(int i=0;i<4;i++)for(int j=0;j<4;j++)if((mask>>i&1)&&(mask>>j&1))v+=cov[i][j];
 double u=r-lambda*v;if(u>best){best=u;bestMask=mask;bCost=c;bRet=r;bVar=v;}}
 cout<<"Selected: ";for(int i=0;i<4;i++)if(bestMask>>i&1)cout<<names[i]<<" ";
 cout<<"\nCost: "<<bCost<<"/"<<budget<<" Return proxy: "<<bRet<<" Variance: "<<bVar<<" Objective: "<<best<<"\n";
 cout<<"Synthetic educational data only; not investment advice.\n";
}