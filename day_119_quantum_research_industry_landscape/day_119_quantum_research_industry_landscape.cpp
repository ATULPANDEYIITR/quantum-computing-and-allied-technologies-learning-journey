#include <iostream>
#include <map>
#include <string>
#include <vector>
using namespace std;
struct Record{string id,type,domain,modality,evidence;int year;};
int main(){
 vector<Record> rows={
 {"P-01","paper","algorithm","simulation","peer_reviewed",2024},
 {"P-02","paper","error_correction","superconducting","peer_reviewed",2025},
 {"H-01","program","hardware","trapped_ion","independent_measurement",2025},
 {"C-01","company","hardware","photonic","company_claim",2026},
 {"S-01","standard","cryptography","post_quantum","published_standard",2024},
 {"P-03","paper","sensing","neutral_atom","preprint",2026},
 {"C-02","company","software","hybrid","company_claim",2025}};
 map<string,int>types,evidence;map<int,int>years;
 for(auto&r:rows){types[r.type]++;evidence[r.evidence]++;years[r.year]++;}
 cout<<"Synthetic quantum research and industry landscape\n";
 cout<<"Source types:\n";for(auto&[k,v]:types)cout<<k<<": "<<v<<"\n";
 cout<<"Evidence levels:\n";for(auto&[k,v]:evidence)cout<<k<<": "<<v<<"\n";
 cout<<"Years:\n";for(auto&[k,v]:years)cout<<k<<": "<<v<<"\n";
}