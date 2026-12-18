import java.util.*;
class Day120FinalQuantumComputingProject {
    record Edge(int u,int v,double w){}
    static double cut(int z,List<Edge>edges){double value=0;for(Edge e:edges)if(((z>>e.u())&1)!=((z>>e.v())&1))value+=e.w();return value;}
    public static void main(String[]args){
        int n=4,size=1<<n;double gamma=.55,beta=.32;
        List<Edge>edges=List.of(new Edge(0,1,2),new Edge(1,2,1),new Edge(2,3,2),new Edge(3,0,1),new Edge(0,2,1));
        double[]re=new double[size],im=new double[size];
        for(int z=0;z<size;z++){double a=-gamma*cut(z,edges);re[z]=Math.cos(a)/Math.sqrt(size);im[z]=Math.sin(a)/Math.sqrt(size);}
        double c=Math.cos(beta),s=Math.sin(beta);
        for(int q=0;q<n;q++)for(int z=0;z<size;z++)if((z&(1<<q))==0){int y=z|(1<<q);double ar=re[z],ai=im[z],br=re[y],bi=im[y];
            re[z]=c*ar+s*bi;im[z]=c*ai-s*br;re[y]=c*br+s*ai;im[y]=c*bi-s*ar;}
        double expected=0,opt=0,maxProb=-1;int best=0;
        double[]p=new double[size];for(int z=0;z<size;z++){p[z]=re[z]*re[z]+im[z]*im[z];expected+=p[z]*cut(z,edges);opt=Math.max(opt,cut(z,edges));if(p[z]>maxProb){maxProb=p[z];best=z;}}
        double optProb=0;for(int z=0;z<size;z++)if(Math.abs(cut(z,edges)-opt)<1e-9)optProb+=p[z];
        System.out.printf("QAOA p=1 expected objective: %.6f%nExact classical optimum: %.3f%nApproximation ratio: %.4f%n",expected,opt,expected/opt);
        System.out.printf("Optimal-sample probability: %.4f%%%nMost likely bitstring: %4s; cut %.3f%n",100*optProb,String.format("%4s",Integer.toBinaryString(best)).replace(' ','0'),cut(best,edges));
        System.out.println("Statevector teaching prototype; no hardware execution.");
    }
}