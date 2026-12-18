class Day118QuantumBenchmarking {
    public static void main(String[]args){
        double[]m={2,4,8,16,32},survival={.9657,.9373,.8922,.8165,.7110};double b=.5,xm=0,ym=0;
        for(int i=0;i<m.length;i++){xm+=m[i]/m.length;ym+=Math.log(survival[i]-b)/m.length;}
        double num=0,den=0;for(int i=0;i<m.length;i++){num+=(m[i]-xm)*(Math.log(survival[i]-b)-ym);den+=(m[i]-xm)*(m[i]-xm);}
        double p=Math.exp(num/den);
        System.out.printf("Decay parameter p: %.6f%nSingle-qubit infidelity proxy: %.6f%%%n",p,100*(1-p)/2);
        System.out.println("Synthetic RB data; fixed offset B=0.5 and no confidence interval.");
    }
}