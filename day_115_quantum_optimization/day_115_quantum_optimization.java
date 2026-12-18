import java.util.*;
class Day115QuantumOptimization {
    static int cut(int z,int[][]e){int c=0;for(int[]x:e)if(((z>>x[0])&1)!=((z>>x[1])&1))c++;return c;}
    public static void main(String[]args){
        int n=3,size=1<<n;int[][]edges={{0,1},{1,2},{0,2}};double gamma=.8,beta=.45;
        double[] re=new double[size],im=new double[size];
        for(int z=0;z<size;z++){double a=-gamma*cut(z,edges);re[z]=Math.cos(a)/Math.sqrt(size);im[z]=Math.sin(a)/Math.sqrt(size);}
        double c=Math.cos(beta),s=Math.sin(beta);
        for(int q=0;q<n;q++)for(int z=0;z<size;z++)if((z&(1<<q))==0){int y=z|(1<<q);double ar=re[z],ai=im[z],br=re[y],bi=im[y];
            re[z]=c*ar+s*bi;im[z]=c*ai-s*br;re[y]=c*br+s*ai;im[y]=c*bi-s*ar;}
        double expected=0;int optimum=0;for(int z=0;z<size;z++){expected+=(re[z]*re[z]+im[z]*im[z])*cut(z,edges);optimum=Math.max(optimum,cut(z,edges));}
        System.out.printf("QAOA p=1 expected cut: %.6f%nClassical optimum: %d%nApproximation ratio: %.4f%n",expected,optimum,expected/optimum);
    }
}