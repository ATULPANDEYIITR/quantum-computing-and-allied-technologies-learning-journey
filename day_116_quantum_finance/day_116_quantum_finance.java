class Day116QuantumFinance {
    public static void main(String[]args){
        String[]n={"QTech","Photonics","Cryo","Sensors"};double[]cost={40,30,20,25},r={.14,.12,.10,.11};
        double[][]cov={{.040,.012,.010,.008},{.012,.035,.009,.007},{.010,.009,.025,.006},{.008,.007,.006,.030}};
        double budget=70,lambda=1.5,best=-Double.MAX_VALUE,bCost=0,bRet=0,bVar=0;int bestMask=0;
        for(int mask=1;mask<16;mask++){double c=0,ret=0,var=0;for(int i=0;i<4;i++)if((mask&(1<<i))!=0){c+=cost[i];ret+=r[i];}
            if(c>budget)continue;for(int i=0;i<4;i++)for(int j=0;j<4;j++)if((mask&(1<<i))!=0&&(mask&(1<<j))!=0)var+=cov[i][j];
            double utility=ret-lambda*var;if(utility>best){best=utility;bestMask=mask;bCost=c;bRet=ret;bVar=var;}}
        System.out.print("Selected: ");for(int i=0;i<4;i++)if((bestMask&(1<<i))!=0)System.out.print(n[i]+" ");
        System.out.printf("%nCost %.1f/%.1f; return proxy %.4f; variance %.5f; objective %.5f%n",bCost,budget,bRet,bVar,best);
        System.out.println("Synthetic educational data only; not investment advice.");
    }
}